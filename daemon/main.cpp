// SPDX-License-Identifier: GPL-3.0-or-later
//
// Caelestia Ardor Delta daemon: sole owner of the mouse hidraw node, JSON-lines
// IPC over a per-user Unix socket.

#include "Protocol.h"

#include <QCoreApplication>
#include <QDir>
#include <QFile>
#include <QJsonDocument>
#include <QJsonObject>
#include <QLocalServer>
#include <QLocalSocket>
#include <QProcessEnvironment>
#include <QSaveFile>
#include <fcntl.h>
#include <sys/file.h>
#include <sys/stat.h>
#include <unistd.h>
#include <csignal>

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

QString settingsPath()
{
    QString base = QProcessEnvironment::systemEnvironment().value(QStringLiteral("XDG_CONFIG_HOME"));
    if (base.isEmpty())
        base = QProcessEnvironment::systemEnvironment().value(QStringLiteral("HOME"), QStringLiteral("/tmp")) + QStringLiteral("/.config");
    const QString dir = base + QStringLiteral("/ardor-delta");
    QDir().mkpath(dir);
    return dir + QStringLiteral("/settings.json");
}

QJsonObject loadSettings()
{
    QFile f(settingsPath());
    if (!f.open(QIODevice::ReadOnly))
        return {};
    const QJsonDocument d = QJsonDocument::fromJson(f.readAll());
    return d.isObject() ? d.object() : QJsonObject();
}

bool saveSettings(const QJsonObject &settings)
{
    QSaveFile f(settingsPath());
    if (!f.open(QIODevice::WriteOnly))
        return false;
    f.write(QJsonDocument(settings).toJson(QJsonDocument::Indented));
    return f.commit();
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
        if (!e.ok()) {
            resp[QStringLiteral("error")] = errorObj(e);
        } else {
            writeTrayIpcSnapshot(snap);
            resp[QStringLiteral("result")] = snapshotToJson(snap);
        }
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
                    writeTrayIpcSnapshot(out);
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
            writeTrayIpcSnapshot(snap);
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
            writeTrayIpcSnapshot(out);
            QJsonObject r = snapshotToJson(out);
            r[QStringLiteral("writes")] = writes;
            resp[QStringLiteral("result")] = r;
        }
    } else if (method == QStringLiteral("settings")) {
        QJsonObject settings = loadSettings();
        settings[QStringLiteral("version")] = QStringLiteral(PROJECT_VERSION);
        resp[QStringLiteral("result")] = settings;
    } else if (method == QStringLiteral("setting")) {
        QJsonObject settings = loadSettings();
        const QString key = params.value(QStringLiteral("key")).toString();
        if (key.isEmpty()) {
            resp[QStringLiteral("error")] = errorObj({QStringLiteral("invalid"), QStringLiteral("Пустой ключ настройки")});
        } else {
            settings[key] = params.value(QStringLiteral("value"));
            if (!saveSettings(settings))
                resp[QStringLiteral("error")] = errorObj({QStringLiteral("io"), QStringLiteral("Не удалось сохранить настройки")});
            else
                resp[QStringLiteral("result")] = QJsonObject{{QStringLiteral("saved"), true}};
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
    const QString sockPath = socketPath();
    const QString lockPath = QFileInfo(sockPath).absolutePath() + QStringLiteral("/daemon.lock");
    const int lockFd = ::open(lockPath.toLocal8Bit().constData(), O_CREAT | O_RDWR, 0600);
    if (lockFd < 0 || ::flock(lockFd, LOCK_EX | LOCK_NB) != 0) {
        if (lockFd >= 0)
            ::close(lockFd);
        qCritical("caelestia-ardor-deltad: daemon is already running");
        return 1;
    }
    QLocalServer server;
    QLocalServer::removeServer(sockPath);
    if (!server.listen(sockPath)) {
        qCritical("caelestia-ardor-deltad: cannot listen on %s: %s", qPrintable(sockPath), qPrintable(server.errorString()));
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
