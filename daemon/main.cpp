// SPDX-License-Identifier: GPL-3.0-or-later
//
// Caelestia Ardor Delta daemon: sole owner of the mouse hidraw node, JSON-lines
// IPC over a per-user Unix socket.

#include "Protocol.h"

#include <QCoreApplication>
#include <QDir>
#include <QJsonDocument>
#include <QJsonObject>
#include <QLocalServer>
#include <QLocalSocket>
#include <QProcessEnvironment>
#include <csignal>
#include <unistd.h>

namespace {

QString socketPath()
{
    QString runtime = QProcessEnvironment::systemEnvironment().value(QStringLiteral("XDG_RUNTIME_DIR"));
    if (runtime.isEmpty())
        runtime = QStringLiteral("/run/user/%1").arg(::getuid());
    const QString dir = runtime + QStringLiteral("/caelestia-ardor-delta");
    QDir().mkpath(dir);
    return dir + QStringLiteral("/daemon.sock");
}

QJsonObject errorObj(const DeviceError &e)
{
    QJsonObject err;
    err[QStringLiteral("code")] = e.code;
    err[QStringLiteral("message")] = e.message;
    return err;
}

QJsonObject dispatch(const QJsonObject &req)
{
    const QString method = req.value(QStringLiteral("method")).toString();
    const QJsonObject params = req.value(QStringLiteral("params")).toObject();
    QJsonObject resp;
    resp[QStringLiteral("id")] = req.value(QStringLiteral("id"));

    if (method == QStringLiteral("status") || method == QStringLiteral("refresh")) {
        Snapshot snap;
        const DeviceError e = readSnapshot(snap);
        if (!e.ok())
            resp[QStringLiteral("error")] = errorObj(e);
        else
            resp[QStringLiteral("result")] = snapshotToJson(snap);
    } else if (method == QStringLiteral("battery")) {
        int pct = 0, mv = 0;
        bool charging = false;
        QString conn;
        const DeviceError e = readBatteryQuick(pct, charging, mv, conn);
        if (!e.ok()) {
            resp[QStringLiteral("error")] = errorObj(e);
        } else {
            QJsonObject r;
            r[QStringLiteral("percent")] = pct;
            r[QStringLiteral("charging")] = charging;
            r[QStringLiteral("mv")] = mv;
            r[QStringLiteral("connection")] = conn;
            resp[QStringLiteral("result")] = r;
        }
    } else if (method == QStringLiteral("apply")) {
        Snapshot base;
        DeviceError e = readSnapshot(base);
        if (!e.ok()) {
            resp[QStringLiteral("error")] = errorObj(e);
        } else {
            Config cfg;
            e = configFromJson(params, base, cfg);
            if (!e.ok()) {
                resp[QStringLiteral("error")] = errorObj(e);
            } else {
                Snapshot out;
                int writes = 0;
                e = applyConfig(cfg, out, writes);
                if (!e.ok()) {
                    resp[QStringLiteral("error")] = errorObj(e);
                } else {
                    QJsonObject r = snapshotToJson(out);
                    r[QStringLiteral("writes")] = writes;
                    resp[QStringLiteral("result")] = r;
                }
            }
        }
    } else if (method == QStringLiteral("backup")) {
        Snapshot snap;
        QString outPath;
        const DeviceError e = saveBackup(params.value(QStringLiteral("path")).toString(), outPath, snap);
        if (!e.ok()) {
            resp[QStringLiteral("error")] = errorObj(e);
        } else {
            QJsonObject r = snapshotToJson(snap);
            r[QStringLiteral("path")] = outPath;
            resp[QStringLiteral("result")] = r;
        }
    } else if (method == QStringLiteral("restore")) {
        Snapshot out;
        int writes = 0;
        const DeviceError e = restoreBackup(params.value(QStringLiteral("path")).toString(), out, writes);
        if (!e.ok()) {
            resp[QStringLiteral("error")] = errorObj(e);
        } else {
            QJsonObject r = snapshotToJson(out);
            r[QStringLiteral("writes")] = writes;
            resp[QStringLiteral("result")] = r;
        }
    } else {
        DeviceError e{QStringLiteral("unknown_method"), QStringLiteral("Неизвестный метод: %1").arg(method)};
        resp[QStringLiteral("error")] = errorObj(e);
    }
    return resp;
}

} // namespace

int main(int argc, char **argv)
{
    QCoreApplication app(argc, argv);
    app.setApplicationName(QStringLiteral("caelestia-ardor-delta"));
    QLocalServer server;
    QLocalServer::removeServer(socketPath());
    if (!server.listen(socketPath())) {
        qCritical("caelestia-ardor-deltad: cannot listen on %s: %s", qPrintable(socketPath()), qPrintable(server.errorString()));
        return 1;
    }
    QObject::connect(&server, &QLocalServer::newConnection, &app, [&server]() {
        while (QLocalSocket *client = server.nextPendingConnection()) {
            QObject::connect(client, &QLocalSocket::readyRead, client, [client]() {
                while (client->canReadLine()) {
                    const QByteArray line = client->readLine().trimmed();
                    if (line.isEmpty())
                        continue;
                    QJsonParseError pe;
                    const QJsonDocument doc = QJsonDocument::fromJson(line, &pe);
                    QJsonObject resp;
                    if (pe.error != QJsonParseError::NoError || !doc.isObject()) {
                        QJsonObject err;
                        err[QStringLiteral("code")] = QStringLiteral("bad_json");
                        err[QStringLiteral("message")] = pe.errorString();
                        resp[QStringLiteral("error")] = err;
                    } else {
                        resp = dispatch(doc.object());
                    }
                    client->write(QJsonDocument(resp).toJson(QJsonDocument::Compact) + '\n');
                    client->flush();
                }
            });
            QObject::connect(client, &QLocalSocket::disconnected, client, &QObject::deleteLater);
        }
    });
    return app.exec();
}
