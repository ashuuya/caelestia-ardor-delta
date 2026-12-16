// SPDX-License-Identifier: GPL-3.0-or-later
//
// CLI for Caelestia Ardor Delta. Talks to the daemon over its Unix socket and
// auto-starts the daemon when nothing is listening yet.

#include "Protocol.h"

#include <QCoreApplication>
#include <QDir>
#include <QElapsedTimer>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QLocalSocket>
#include <QProcess>
#include <QProcessEnvironment>
#include <QThread>
#include <QStandardPaths>
#include <unistd.h>

int runTray(QCoreApplication &app, const QStringList &args);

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

bool exchange(const QJsonObject &req, QJsonObject &result, QString &errorCode, QString &errorMessage)
{
    QLocalSocket sock;
    QElapsedTimer timer;
    timer.start();
    while (sock.state() != QLocalSocket::ConnectedState && timer.elapsed() < 2000) {
        sock.connectToServer(socketPath());
        if (sock.waitForConnected(200))
            break;
        QThread::msleep(50);
    }
    if (sock.state() != QLocalSocket::ConnectedState) {
        const QString daemon = QCoreApplication::applicationDirPath() + QStringLiteral("/caelestia-ardor-deltad");
        if (QFileInfo::exists(daemon))
            QProcess::startDetached(daemon, {});
        timer.restart();
        while (sock.state() != QLocalSocket::ConnectedState && timer.elapsed() < 3000) {
            sock.connectToServer(socketPath());
            if (sock.waitForConnected(200))
                break;
            QThread::msleep(80);
        }
    }
    if (sock.state() != QLocalSocket::ConnectedState) {
        errorCode = QStringLiteral("daemon");
        errorMessage = QStringLiteral("Демон caelestia-ardor-deltad не запущен");
        return false;
    }
    sock.write(QJsonDocument(req).toJson(QJsonDocument::Compact) + '\n');
    sock.flush();
    while (!sock.canReadLine()) {
        if (!sock.waitForReadyRead(12000)) {
            errorCode = QStringLiteral("timeout");
            errorMessage = QStringLiteral("Демон не ответил");
            return false;
        }
    }
    QJsonParseError pe;
    const QJsonDocument doc = QJsonDocument::fromJson(sock.readLine().trimmed(), &pe);
    if (pe.error != QJsonParseError::NoError || !doc.isObject()) {
        errorCode = QStringLiteral("bad_reply");
        errorMessage = pe.errorString();
        return false;
    }
    const QJsonObject obj = doc.object();
    if (obj.contains(QStringLiteral("error"))) {
        const QJsonObject err = obj.value(QStringLiteral("error")).toObject();
        errorCode = err.value(QStringLiteral("code")).toString();
        errorMessage = err.value(QStringLiteral("message")).toString();
        return false;
    }
    result = obj.value(QStringLiteral("result")).toObject();
    return true;
}

int call(const QString &method, const QJsonObject &params, QJsonObject &result)
{
    QJsonObject req;
    req[QStringLiteral("id")] = 1;
    req[QStringLiteral("method")] = method;
    req[QStringLiteral("params")] = params;
    QString code, msg;
    if (!exchange(req, result, code, msg)) {
        fprintf(stderr, "Ошибка: %s\n", qPrintable(msg));
        return 1;
    }
    return 0;
}

void printStatus(const QJsonObject &s)
{
    const QString chg = s.value(QStringLiteral("batteryCharging")).toBool() ? QStringLiteral("заряжается") : QStringLiteral("разрядка");
    printf("Ardor Delta (Compx 8K · PAW3950)\n");
    printf("  Узел и связь : %s · %s (3554:%04x)\n", qPrintable(s.value(QStringLiteral("hidrawPath")).toString()),
           qPrintable(s.value(QStringLiteral("connection")).toString()), s.value(QStringLiteral("usbPid")).toInt());
    printf("  Идентификатор: CID=%d MID=%d · Прошивка %s\n", s.value(QStringLiteral("cid")).toInt(),
           s.value(QStringLiteral("mid")).toInt(), qPrintable(s.value(QStringLiteral("firmware")).toString()));
    printf("  Аккумулятор  : %d%% (%d мВ, %s)\n", s.value(QStringLiteral("batteryPercent")).toInt(),
           s.value(QStringLiteral("batteryMv")).toInt(), qPrintable(chg));
    printf("  Частота      : %d Гц\n", s.value(QStringLiteral("reportRate")).toInt());
    printf("  Активный DPI : %d DPI (ступень %d из %d)\n", s.value(QStringLiteral("dpiStages")).toArray().at(s.value(QStringLiteral("currentDpiStage")).toInt()).toInt(),
           s.value(QStringLiteral("currentDpiStage")).toInt() + 1, s.value(QStringLiteral("maxDpiStages")).toInt());
    const QJsonArray dpi = s.value(QStringLiteral("dpiStages")).toArray();
    const QJsonArray cols = s.value(QStringLiteral("dpiColors")).toArray();
    printf("  Ступени DPI  : ");
    for (int i = 0; i < dpi.size(); ++i) {
        if (i)
            printf(", ");
        printf("%s%d (#%06x)", i == s.value(QStringLiteral("currentDpiStage")).toInt() ? "*" : "", dpi.at(i).toInt(), cols.at(i).toInt());
    }
    printf("\n");
    const QJsonArray buttons = s.value(QStringLiteral("buttons")).toArray();
    printf("  Кнопки       :\n");
    for (int i = 0; i < buttons.size(); ++i)
        printf("    %d: %s\n", i + 1, qPrintable(buttons.at(i).toString()));
}

} // namespace

int main(int argc, char **argv)
{
    QCoreApplication app(argc, argv);
    QStringList args = app.arguments().mid(1);
    if (args.isEmpty() || args.first() == QStringLiteral("gui")) {
        const QString exe = QStandardPaths::findExecutable(QStringLiteral("caelestia-ardor-delta"));
        if (exe.isEmpty() || !QProcess::startDetached(exe, {})) {
            fprintf(stderr, "Не удалось запустить окно Ardor Delta\n");
            return 1;
        }
        return 0;
    }
    const QString cmd = args.takeFirst();
    if (cmd == QStringLiteral("tray"))
        return runTray(app, args);
    QJsonObject params, result;
    if (cmd == QStringLiteral("status")) {
        if (call(QStringLiteral("status"), params, result) != 0)
            return 1;
        printStatus(result);
        return 0;
    }
    if (cmd == QStringLiteral("battery")) {
        if (call(QStringLiteral("battery"), params, result) != 0)
            return 1;
        printf("%d%% (%d mV, %s, %s)\n", result.value(QStringLiteral("percent")).toInt(), result.value(QStringLiteral("mv")).toInt(),
               result.value(QStringLiteral("charging")).toBool() ? "charging" : "discharging",
               qPrintable(result.value(QStringLiteral("connection")).toString()));
        return 0;
    }
    if (cmd == QStringLiteral("dpi")) {
        if (args.isEmpty()) {
            fprintf(stderr, "Ошибка: не указано значение DPI\n");
            return 1;
        }
        const int want = args.first().toInt();
        if (want < 50 || want > 30000) {
            fprintf(stderr, "Ошибка: DPI должен быть от 50 до 30000 (шаг 50)\n");
            return 1;
        }
        if (call(QStringLiteral("status"), params, result) != 0)
            return 1;
        QJsonObject p = result;
        const int snapped = ((qBound(50, want, 30000) + 25) / 50) * 50;
        QJsonArray dpi = p.value(QStringLiteral("dpiStages")).toArray();
        const int maxStages = p.value(QStringLiteral("maxDpiStages")).toInt();
        int active = p.value(QStringLiteral("currentDpiStage")).toInt();
        bool matched = false;
        for (int i = 0; i < maxStages; ++i) {
            if (dpi.at(i).toInt() == snapped) {
                active = i;
                matched = true;
                break;
            }
        }
        if (!matched)
            dpi[active] = snapped;
        p[QStringLiteral("dpiStages")] = dpi;
        p[QStringLiteral("currentDpiStage")] = active;
        if (call(QStringLiteral("apply"), p, result) != 0)
            return 1;
        printf("Установлено %d DPI (ступень %d/%d, записано полей: %d)\n",
               result.value(QStringLiteral("dpiStages")).toArray().at(result.value(QStringLiteral("currentDpiStage")).toInt()).toInt(),
               result.value(QStringLiteral("currentDpiStage")).toInt() + 1, result.value(QStringLiteral("maxDpiStages")).toInt(),
               result.value(QStringLiteral("writes")).toInt());
        return 0;
    }
    if (cmd == QStringLiteral("rate")) {
        if (args.isEmpty()) {
            fprintf(stderr, "Ошибка: не указана частота\n");
            return 1;
        }
        const int hz = args.first().toInt();
        if (hz != 125 && hz != 250 && hz != 500 && hz != 1000 && hz != 2000 && hz != 4000 && hz != 8000) {
            fprintf(stderr, "Ошибка: Допустимые частоты опроса: 125, 250, 500, 1000, 2000, 4000, 8000 Гц\n");
            return 1;
        }
        if (call(QStringLiteral("status"), params, result) != 0)
            return 1;
        QJsonObject p = result;
        p[QStringLiteral("reportRate")] = hz;
        if (call(QStringLiteral("apply"), p, result) != 0)
            return 1;
        printf("Частота опроса: %d Гц (записано полей: %d)\n", result.value(QStringLiteral("reportRate")).toInt(),
               result.value(QStringLiteral("writes")).toInt());
        return 0;
    }
    if (cmd == QStringLiteral("backup")) {
        if (!args.isEmpty())
            params[QStringLiteral("path")] = args.first();
        if (call(QStringLiteral("backup"), params, result) != 0)
            return 1;
        printf("Резервная копия EEPROM (256 Б) сохранена: %s\n", qPrintable(result.value(QStringLiteral("path")).toString()));
        return 0;
    }
    if (cmd == QStringLiteral("restore")) {
        if (!args.isEmpty())
            params[QStringLiteral("path")] = args.first();
        if (call(QStringLiteral("restore"), params, result) != 0)
            return 1;
        printf("Дамп восстановлен (обновлено полей: %d, активный DPI: %d, частота: %d Гц)\n",
               result.value(QStringLiteral("writes")).toInt(),
               result.value(QStringLiteral("dpiStages")).toArray().at(result.value(QStringLiteral("currentDpiStage")).toInt()).toInt(),
               result.value(QStringLiteral("reportRate")).toInt());
        return 0;
    }
    fprintf(stderr, "Неизвестная команда: %s\n", qPrintable(cmd));
    return 1;
}
