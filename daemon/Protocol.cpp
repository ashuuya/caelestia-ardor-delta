// SPDX-License-Identifier: GPL-3.0-or-later

#include "Protocol.h"

#include <QDateTime>
#include <QDir>
#include <QElapsedTimer>
#include <QFile>
#include <QFileInfo>
#include <QSaveFile>
#include <QJsonArray>
#include <QProcessEnvironment>
#include <QRandomGenerator>
#include <QtEndian>

#include <cerrno>
#include <fcntl.h>
#include <poll.h>
#include <sys/file.h>
#include <sys/stat.h>
#include <unistd.h>

namespace {

constexpr int VID = 0x3554;
constexpr int PID_WIRED_A = 0xF515;
constexpr int PID_WIRED_B = 0xF5F6;
constexpr int PID_WIRELESS = 0xF517;
constexpr int REPORT_ID = 8;
constexpr int PACKET_LEN = 16;
constexpr int EEPROM_SIZE = 256;

constexpr quint8 CMD_ENCRYPT = 0x01;
constexpr quint8 CMD_PC_DRIVER = 0x02;
constexpr quint8 CMD_BATTERY = 0x04;
constexpr quint8 CMD_WRITE_FLASH = 0x07;
constexpr quint8 CMD_READ_FLASH = 0x08;
constexpr quint8 CMD_READ_VERSION = 0x12;

constexpr int OFF_REPORT_RATE = 0;
constexpr int OFF_MAX_DPI_STAGE = 2;
constexpr int OFF_CURRENT_DPI = 4;
constexpr int OFF_TURBO_20K = 8;
constexpr int OFF_LOD = 10;
constexpr int OFF_DPI_VALUES = 12;
constexpr int OFF_DPI_COLORS = 44;
constexpr int OFF_LIGHT_MODE = 76;
constexpr int OFF_LIGHT_BRIGHTNESS = 78;
constexpr int OFF_LIGHT_SPEED = 80;
constexpr int OFF_LIGHT_STATE = 82;
constexpr int OFF_KEY_FUNCTION = 96;
constexpr int OFF_DEBOUNCE = 169;
constexpr int OFF_MOTION_SYNC = 171;
constexpr int OFF_SLEEP_TIME = 173;
constexpr int OFF_ANGLE_SNAP = 175;
constexpr int OFF_RIPPLE = 177;
constexpr int OFF_PERF_STATE = 181;
constexpr int OFF_PERF_TIME = 183;
constexpr int OFF_SENSOR_MODE = 185;

constexpr int DPI_MIN = 50;
constexpr int DPI_MAX = 30000;
constexpr int DPI_STEP = 50;
constexpr int DPI_MAX_STAGES_UI = 6;
constexpr int DPI_SLOTS_HW = 8;

bool isWired(int pid) { return pid == PID_WIRED_A || pid == PID_WIRED_B; }

int rateToCode(int hz)
{
    switch (hz) {
    case 125: return 0x08;
    case 250: return 0x04;
    case 500: return 0x02;
    case 1000: return 0x01;
    case 2000: return 0x10;
    case 4000: return 0x20;
    case 8000: return 0x40;
    default: return 0;
    }
}

int codeToRate(int code)
{
    switch (code) {
    case 0x08: return 125;
    case 0x04: return 250;
    case 0x02: return 500;
    case 0x01: return 1000;
    case 0x10: return 2000;
    case 0x20: return 4000;
    case 0x40: return 8000;
    default: return 1000;
    }
}

bool validRate(int hz) { return rateToCode(hz) != 0; }
bool validLod(int code) { return code == 3 || code == 1 || code == 2; }

QString connectionLabel(int deviceType)
{
    switch (deviceType) {
    case 0: return QStringLiteral("2.4 ГГц (1K)");
    case 1: return QStringLiteral("2.4 ГГц (4K)");
    case 2: return QStringLiteral("USB-C кабель (1K)");
    case 3: return QStringLiteral("USB-C кабель (8K)");
    case 4: return QStringLiteral("2.4 ГГц (2K)");
    case 5: return QStringLiteral("2.4 ГГц (8K)");
    default: return QStringLiteral("2.4 ГГц");
    }
}

quint8 sealPairVal(int v) { return static_cast<quint8>(v & 0xFF); }
QByteArray sealPair(int val)
{
    const quint8 v = sealPairVal(val);
    QByteArray r(2, '\0');
    r[0] = static_cast<char>(v);
    r[1] = static_cast<char>((85 - v) & 0xFF);
    return r;
}

bool checkPair(const QByteArray &d, int off, int &val)
{
    if (off + 1 >= d.size())
        return false;
    const quint8 v = static_cast<quint8>(d[off]);
    const quint8 chk = static_cast<quint8>(d[off + 1]);
    val = v;
    return ((v + chk) & 0xFF) == 85;
}

QByteArray sealRecord3(int b0, int b1, int b2)
{
    const int s = (b0 + b1 + b2) & 0xFF;
    QByteArray r(4, '\0');
    r[0] = static_cast<char>(b0 & 0xFF);
    r[1] = static_cast<char>(b1 & 0xFF);
    r[2] = static_cast<char>(b2 & 0xFF);
    r[3] = static_cast<char>((85 - s) & 0xFF);
    return r;
}

bool record4Valid(const QByteArray &rec)
{
    if (rec.size() != 4)
        return false;
    int sum = 0;
    for (char c : rec)
        sum += static_cast<quint8>(c);
    return (sum & 0xFF) == 85;
}

int snapDpi(int dpi)
{
    const int clamped = qBound(DPI_MIN, dpi, DPI_MAX);
    return ((clamped + DPI_STEP / 2) / DPI_STEP) * DPI_STEP;
}

QByteArray encodeDpi(int dpi)
{
    const int d = snapDpi(dpi);
    const int val = d / DPI_STEP - 1;
    const int hi = (val >> 8) & 0x03;
    const int lo = val & 0xFF;
    const int flags = ((hi << 2) | (hi << 6)) & 0xFF;
    return sealRecord3(lo, lo, flags);
}

bool decodeDpi(const QByteArray &rec, int &out)
{
    if (!record4Valid(rec))
        return false;
    const bool doubled = static_cast<quint8>(rec[2]) & 0x01;
    const int hi = (static_cast<quint8>(rec[2]) >> 2) & 0x03;
    const int dpi = (((hi << 8) | static_cast<quint8>(rec[0])) + 1) * DPI_STEP;
    out = doubled ? dpi * 2 : dpi;
    return true;
}

QByteArray encodeColor(int rgb)
{
    return sealRecord3((rgb >> 16) & 0xFF, (rgb >> 8) & 0xFF, rgb & 0xFF);
}

bool decodeColor(const QByteArray &rec, int &out)
{
    if (!record4Valid(rec))
        return false;
    out = (static_cast<quint8>(rec[0]) << 16) | (static_cast<quint8>(rec[1]) << 8) | static_cast<quint8>(rec[2]);
    return true;
}

int brightnessToRaw(int level)
{
    switch (level) {
    case 1: return 16;
    case 5: return 128;
    case 9: return 230;
    case 10: return 255;
    default: return 30 * (qBound(1, level, 5) - 1);
    }
}

int brightnessFromRaw(int raw)
{
    if (raw != 0 && raw % 30 == 0)
        return qBound(2, raw / 30 + 1, 5);
    switch (raw) {
    case 16: return 1;
    case 128: return 5;
    case 230: return 5;
    case 255: return 5;
    default: return 3;
    }
}

quint8 packetChecksum(const QByteArray &pkt16)
{
    int sum = 0;
    for (int i = 0; i < 15; ++i)
        sum += static_cast<quint8>(pkt16[i]);
    return static_cast<quint8>(((85 - (sum & 0xFF)) - REPORT_ID) & 0xFF);
}

QByteArray buildPacket(quint8 cmd, const QByteArray &payload = QByteArray(), int addr = -1, int length = -1)
{
    QByteArray p(PACKET_LEN, '\0');
    p[0] = static_cast<char>(cmd);
    if (addr >= 0 && length >= 0) {
        p[2] = static_cast<char>((addr >> 8) & 0xFF);
        p[3] = static_cast<char>(addr & 0xFF);
        p[4] = static_cast<char>(length & 0xFF);
    } else {
        p[4] = static_cast<char>(payload.size() & 0xFF);
    }
    const int n = qMin(payload.size(), 10);
    for (int i = 0; i < n; ++i)
        p[5 + i] = payload[i];
    p[15] = static_cast<char>(packetChecksum(p));
    return p;
}

bool findHidrawNode(QString &devPath, int &pid)
{
    QDir sys(QStringLiteral("/sys/class/hidraw"));
    const QStringList entries = sys.entryList(QStringList() << QStringLiteral("hidraw*"), QDir::Dirs | QDir::NoDotAndDotDot, QDir::Name);
    struct Found { QString dev; int pid; bool rw; };
    QVector<Found> found;
    const QList<int> pids = {PID_WIRELESS, PID_WIRED_A, PID_WIRED_B};
    for (const QString &e : entries) {
        const QString base = sys.filePath(e);
        QFile uev(base + QStringLiteral("/device/uevent"));
        if (!uev.open(QIODevice::ReadOnly | QIODevice::Text))
            continue;
        QString hidId;
        for (const QString &line : QString::fromUtf8(uev.readAll()).split('\n')) {
            if (line.startsWith(QStringLiteral("HID_ID=")))
                hidId = line.mid(7).toUpper();
        }
        int matched = 0;
        for (int p : pids) {
            const QString tag = QStringLiteral("0000%1:0000%2")
                                    .arg(VID, 4, 16, QLatin1Char('0'))
                                    .arg(p, 4, 16, QLatin1Char('0'))
                                    .toUpper();
            if (hidId.contains(tag)) {
                matched = p;
                break;
            }
        }
        if (!matched)
            continue;
        QFile rd(base + QStringLiteral("/device/report_descriptor"));
        if (!rd.open(QIODevice::ReadOnly))
            continue;
        const QByteArray desc = rd.readAll();
        bool hasFf02Rep8 = false;
        for (int i = 0; i + 3 <= desc.size(); ++i) {
            if (static_cast<quint8>(desc[i]) == 0x06 && static_cast<quint8>(desc[i + 1]) == 0x02 && static_cast<quint8>(desc[i + 2]) == 0xFF) {
                for (int j = i; j + 2 <= qMin(desc.size(), i + 16); ++j) {
                    if (static_cast<quint8>(desc[j]) == 0x85 && static_cast<quint8>(desc[j + 1]) == REPORT_ID) {
                        hasFf02Rep8 = true;
                        break;
                    }
                }
            }
            if (hasFf02Rep8)
                break;
        }
        if (!hasFf02Rep8)
            continue;
        const QString dev = QStringLiteral("/dev/") + e;
        found.push_back({dev, matched, ::access(dev.toLocal8Bit().constData(), R_OK | W_OK) == 0});
    }
    if (found.isEmpty())
        return false;
    for (const Found &f : found) {
        if (isWired(f.pid)) {
            devPath = f.dev;
            pid = f.pid;
            return true;
        }
    }
    devPath = found.first().dev;
    pid = found.first().pid;
    return true;
}

QByteArray transfer(int fd, const QByteArray &pkt, int tries = 10, int windowMs = 300)
{
    const int echo = (static_cast<quint8>(pkt[0]) == CMD_READ_FLASH || static_cast<quint8>(pkt[0]) == CMD_WRITE_FLASH) ? 5 : 3;
    QByteArray wire;
    wire.append(static_cast<char>(REPORT_ID));
    wire.append(pkt);
    for (int t = 0; t < tries; ++t) {
        const ssize_t w = ::write(fd, wire.constData(), wire.size());
        if (w < 0) {
            if (errno != EAGAIN)
                ::usleep(30000);
            else
                ::usleep(30000);
            continue;
        }
        QElapsedTimer timer;
        timer.start();
        while (timer.elapsed() < windowMs) {
            pollfd pfd{fd, POLLIN, 0};
            const int pr = ::poll(&pfd, 1, 20);
            if (pr <= 0)
                continue;
            QByteArray buf(64, '\0');
            const ssize_t n = ::read(fd, buf.data(), buf.size());
            if (n < 0) {
                if (errno == EAGAIN || errno == EINTR)
                    continue;
                break;
            }
            if (n < 17 || static_cast<quint8>(buf[0]) != REPORT_ID)
                continue;
            const QByteArray body = buf.mid(1, 16);
            if (packetChecksum(body) != static_cast<quint8>(body[15]))
                continue;
            bool match = true;
            for (int i = 0; i < echo; ++i) {
                if (pkt[i] != body[i]) {
                    match = false;
                    break;
                }
            }
            if (match)
                return body;
        }
    }
    return QByteArray();
}

class HidLock {
public:
    explicit HidLock(bool nonblocking = false)
    {
        QDir().mkpath(stateDir());
        m_fd = ::open((stateDir() + QStringLiteral("/hid.lock")).toLocal8Bit().constData(), O_CREAT | O_RDWR, 0600);
        if (m_fd >= 0 && ::flock(m_fd, LOCK_EX | (nonblocking ? LOCK_NB : 0)) != 0) {
            ::close(m_fd);
            m_fd = -1;
        }
    }
    ~HidLock()
    {
        if (m_fd >= 0) {
            ::flock(m_fd, LOCK_UN);
            ::close(m_fd);
        }
    }
    bool isLocked() const { return m_fd >= 0; }
    HidLock(const HidLock &) = delete;
    HidLock &operator=(const HidLock &) = delete;

private:
    int m_fd = -1;
};

struct Session {
    int fd = -1;
    QString dev;
    int pid = 0;
    QByteArray hs;
    ~Session()
    {
        if (fd >= 0)
            ::close(fd);
    }
};

DeviceError openSession(Session &s)
{
    if (!findHidrawNode(s.dev, s.pid)) {
        return {QStringLiteral("not_found"),
                QStringLiteral("Устройство Ardor Delta (3554:f517 / 3554:f515 / 3554:f5f6) не найдено. Проверьте подключение ресивера или кабеля.")};
    }
    if (::access(s.dev.toLocal8Bit().constData(), R_OK | W_OK) != 0) {
        return {QStringLiteral("no_access"),
                QStringLiteral("Нет прав доступа к %1. Проверьте правило /etc/udev/rules.d/70-compx-delta.rules.").arg(s.dev)};
    }
    s.fd = ::open(s.dev.toLocal8Bit().constData(), O_RDWR | O_NONBLOCK);
    if (s.fd < 0) {
        return {QStringLiteral("no_access"), QStringLiteral("Не удалось открыть %1: %2").arg(s.dev, QString::fromLocal8Bit(strerror(errno)))};
    }
    QByteArray rnd(8, '\0');
    for (int i = 0; i < 4; ++i)
        rnd[i] = static_cast<char>(QRandomGenerator::global()->bounded(256));
    s.hs = transfer(s.fd, buildPacket(CMD_ENCRYPT, rnd));
    if (s.hs.isEmpty()) {
        return {QStringLiteral("asleep"), QStringLiteral("Нет ответа от ресивера/мыши. Слегка сдвиньте мышь и повторите.")};
    }
    transfer(s.fd, buildPacket(CMD_PC_DRIVER, QByteArray(1, '\x01')), 3, 150);
    return {};
}

DeviceError readEepromLocked(int fd, QByteArray &ee)
{
    ee.clear();
    for (int addr = 0; addr < EEPROM_SIZE; addr += 10) {
        const int len = qMin(10, EEPROM_SIZE - addr);
        const QByteArray rep = transfer(fd, buildPacket(CMD_READ_FLASH, QByteArray(), addr, len));
        if (rep.isEmpty()) {
            return {QStringLiteral("asleep"), QStringLiteral("Мышь находится в режиме сна. Сдвиньте её для чтения памяти.")};
        }
        ee.append(rep.mid(5, len));
    }
    return {};
}

DeviceError parseEeprom(const QByteArray &ee, Snapshot &snap)
{
    if (ee.size() < EEPROM_SIZE)
        return {QStringLiteral("protocol"), QStringLiteral("Неполный дамп EEPROM (%1 байт вместо %2).").arg(ee.size()).arg(EEPROM_SIZE)};

    int rateRaw = 0, maxSt = 0, curSt = 0, lodV = 0;
    if (!checkPair(ee, OFF_REPORT_RATE, rateRaw) || !checkPair(ee, OFF_MAX_DPI_STAGE, maxSt) || !checkPair(ee, OFF_CURRENT_DPI, curSt) || !checkPair(ee, OFF_LOD, lodV))
        return {QStringLiteral("protocol"), QStringLiteral("Ошибка контрольной суммы базовых параметров EEPROM")};

    snap.reportRate = codeToRate(rateRaw);
    const int maxStages = qBound(1, maxSt, DPI_SLOTS_HW);
    snap.currentDpiStage = qBound(0, curSt, maxStages - 1);

    static const int defaultsDpi[DPI_SLOTS_HW] = {400, 1000, 1600, 3200, 6400, 12800, 16000, 30000};
    static const int defaultsCol[DPI_SLOTS_HW] = {0xFF0000, 0xFFFFFF, 0x00FFFF, 0x00FF40, 0xFFFF00, 0xFF00FF, 0x3B82F6, 0xF97316};
    snap.dpiStages.clear();
    snap.dpiColors.clear();
    for (int i = 0; i < DPI_SLOTS_HW; ++i) {
        int d = 0, c = 0;
        if (!decodeDpi(ee.mid(OFF_DPI_VALUES + i * 4, 4), d))
            d = defaultsDpi[i];
        if (!decodeColor(ee.mid(OFF_DPI_COLORS + i * 4, 4), c))
            c = defaultsCol[i];
        snap.dpiStages.append(snapDpi(d));
        snap.dpiColors.append(c);
    }

    int debV = 0, msV = 0, slpV = 0, angV = 0, ripV = 0, perfV = 0, ptimeV = 0, smodeV = 0, turboV = 0;
    const bool debOk = checkPair(ee, OFF_DEBOUNCE, debV);
    const bool msOk = checkPair(ee, OFF_MOTION_SYNC, msV);
    const bool slpOk = checkPair(ee, OFF_SLEEP_TIME, slpV);
    const bool angOk = checkPair(ee, OFF_ANGLE_SNAP, angV);
    const bool ripOk = checkPair(ee, OFF_RIPPLE, ripV);
    const bool perfOk = checkPair(ee, OFF_PERF_STATE, perfV);
    const bool ptimeOk = checkPair(ee, OFF_PERF_TIME, ptimeV);
    const bool smodeOk = checkPair(ee, OFF_SENSOR_MODE, smodeV);
    const bool turboOk = checkPair(ee, OFF_TURBO_20K, turboV);

    int lModeRaw = 0, lBriRaw = 0, lSpdRaw = 0, lStateRaw = 0;
    const bool lmOk = checkPair(ee, OFF_LIGHT_MODE, lModeRaw);
    const bool lbOk = checkPair(ee, OFF_LIGHT_BRIGHTNESS, lBriRaw);
    const bool lsOk = checkPair(ee, OFF_LIGHT_SPEED, lSpdRaw);
    const bool lstOk = checkPair(ee, OFF_LIGHT_STATE, lStateRaw);
    int uiLightMode = 0;
    if (lStateRaw != 0 && lstOk)
        uiLightMode = (lmOk && lModeRaw == 2) ? 2 : 1;

    snap.buttons.clear();
    for (int b = 0; b < 6; ++b)
        snap.buttons.append(ee.mid(OFF_KEY_FUNCTION + b * 4, 4));

    snap.maxDpiStages = qMin(maxStages, DPI_MAX_STAGES_UI);
    snap.currentDpiStage = qMin(snap.currentDpiStage, DPI_MAX_STAGES_UI - 1);
    snap.dpiStages = snap.dpiStages.mid(0, DPI_MAX_STAGES_UI);
    snap.dpiColors = snap.dpiColors.mid(0, DPI_MAX_STAGES_UI);
    snap.lodCode = validLod(lodV) ? lodV : 3;
    snap.debounceMs = (debOk && debV >= 0 && debV <= 20) ? debV : 0;
    snap.motionSync = msOk ? (msV != 0) : true;
    snap.angleSnap = angOk ? (angV != 0) : false;
    snap.ripple = ripOk ? (ripV != 0) : false;
    snap.sleepCode = slpOk ? slpV : 6;
    snap.sensorMode = smodeOk ? (smodeV == 1 ? 1 : 0) : 1;
    snap.perfState = perfOk ? (perfV != 0) : false;
    snap.perfTimeCode = ptimeOk ? ptimeV : 30;
    snap.turbo20k = turboOk ? (turboV != 0) : false;
    snap.lightMode = uiLightMode;
    snap.lightBrightness = lbOk ? brightnessFromRaw(lBriRaw) : 5;
    snap.lightSpeed = lsOk ? qBound(1, lSpdRaw, 5) : 3;
    snap.rawEeprom = ee.left(EEPROM_SIZE);
    return {};
}

struct Write {
    int addr;
    QByteArray payload;
    QString label;
};

DeviceError computeWrites(const Snapshot &base, const Config &t, QVector<Write> &writes)
{
    writes.clear();
    if (!validRate(t.reportRate))
        return {QStringLiteral("invalid"), QStringLiteral("Неподдерживаемая частота опроса: %1 Гц").arg(t.reportRate)};
    if (!validLod(t.lodCode))
        return {QStringLiteral("invalid"), QStringLiteral("Недопустимый код LOD: %1").arg(t.lodCode)};
    if (t.maxDpiStages < 1 || t.maxDpiStages > DPI_MAX_STAGES_UI)
        return {QStringLiteral("invalid"), QStringLiteral("Количество ступеней DPI должно быть от 1 до 6")};
    if (t.currentDpiStage < 0 || t.currentDpiStage >= t.maxDpiStages)
        return {QStringLiteral("invalid"), QStringLiteral("Индекс активной ступени DPI вне диапазона")};
    if (t.debounceMs < 0 || t.debounceMs > 20)
        return {QStringLiteral("invalid"), QStringLiteral("Debounce должен быть в пределах 0–20 мс")};
    if (t.buttons.size() != 6)
        return {QStringLiteral("invalid"), QStringLiteral("Таблица кнопок должна содержать 6 записей")};
    const QByteArray leftClick = QByteArray::fromHex("01010053");
    bool hasLeft = false;
    for (const QByteArray &b : t.buttons) {
        if (!record4Valid(b))
            return {QStringLiteral("invalid"), QStringLiteral("Неверная контрольная сумма записи кнопки")};
        if (b == leftClick)
            hasLeft = true;
    }
    if (!hasLeft)
        return {QStringLiteral("invalid"), QStringLiteral("Хотя бы одна кнопка мыши обязана оставаться «Левым кликом (ЛКМ)»")};

    if (t.reportRate != base.reportRate)
        writes.push_back({OFF_REPORT_RATE, sealPair(rateToCode(t.reportRate)), QStringLiteral("Частота %1 Гц").arg(t.reportRate)});

    for (int i = 0; i < t.maxDpiStages; ++i) {
        const int newDpi = snapDpi(t.dpiStages.value(i, 1000));
        if (i >= base.dpiStages.size() || newDpi != base.dpiStages[i])
            writes.push_back({OFF_DPI_VALUES + i * 4, encodeDpi(newDpi), QStringLiteral("DPI ступень %1: %2").arg(i + 1).arg(newDpi)});
        const int newCol = t.dpiColors.value(i, 0xFFFFFF) & 0xFFFFFF;
        if (i >= base.dpiColors.size() || newCol != base.dpiColors[i])
            writes.push_back({OFF_DPI_COLORS + i * 4, encodeColor(newCol), QStringLiteral("Цвет ступени %1").arg(i + 1)});
    }
    if (t.maxDpiStages != base.maxDpiStages)
        writes.push_back({OFF_MAX_DPI_STAGE, sealPair(t.maxDpiStages), QStringLiteral("Число ступеней DPI: %1").arg(t.maxDpiStages)});
    if (t.currentDpiStage != base.currentDpiStage)
        writes.push_back({OFF_CURRENT_DPI, sealPair(t.currentDpiStage), QStringLiteral("Активная ступень DPI: %1").arg(t.currentDpiStage + 1)});
    if (t.lodCode != base.lodCode)
        writes.push_back({OFF_LOD, sealPair(t.lodCode), QStringLiteral("LOD: %1").arg(t.lodCode)});
    if (t.debounceMs != base.debounceMs)
        writes.push_back({OFF_DEBOUNCE, sealPair(t.debounceMs), QStringLiteral("Debounce: %1 мс").arg(t.debounceMs)});
    if (t.motionSync != base.motionSync)
        writes.push_back({OFF_MOTION_SYNC, sealPair(t.motionSync ? 1 : 0), QStringLiteral("Motion Sync")});
    if (t.angleSnap != base.angleSnap)
        writes.push_back({OFF_ANGLE_SNAP, sealPair(t.angleSnap ? 1 : 0), QStringLiteral("Angle Snapping")});
    if (t.ripple != base.ripple)
        writes.push_back({OFF_RIPPLE, sealPair(t.ripple ? 1 : 0), QStringLiteral("Ripple Control")});
    if (t.sleepCode != base.sleepCode)
        writes.push_back({OFF_SLEEP_TIME, sealPair(t.sleepCode), QStringLiteral("Таймер сна")});
    if (t.sensorMode != base.sensorMode)
        writes.push_back({OFF_SENSOR_MODE, sealPair(t.sensorMode == 1 ? 1 : 0), QStringLiteral("Режим сенсора")});
    if (t.perfState != base.perfState)
        writes.push_back({OFF_PERF_STATE, sealPair(t.perfState ? 1 : 0), QStringLiteral("Пиковый режим")});
    if (t.perfTimeCode != base.perfTimeCode)
        writes.push_back({OFF_PERF_TIME, sealPair(t.perfTimeCode), QStringLiteral("Таймер пикового режима")});
    if (t.turbo20k != base.turbo20k)
        writes.push_back({OFF_TURBO_20K, sealPair(t.turbo20k ? 1 : 0), QStringLiteral("20K FPS")});

    if (t.lightBrightness != base.lightBrightness)
        writes.push_back({OFF_LIGHT_BRIGHTNESS, sealPair(brightnessToRaw(t.lightBrightness)), QStringLiteral("Яркость индикатора")});
    if (t.lightSpeed != base.lightSpeed)
        writes.push_back({OFF_LIGHT_SPEED, sealPair(qBound(1, t.lightSpeed, 5)), QStringLiteral("Скорость дыхания")});
    if (t.lightMode != base.lightMode) {
        if (t.lightMode == 0) {
            writes.push_back({OFF_LIGHT_STATE, sealPair(0), QStringLiteral("Индикатор: Выкл")});
        } else {
            writes.push_back({OFF_LIGHT_MODE, sealPair(t.lightMode), QStringLiteral("Режим индикатора")});
            if (base.lightMode == 0)
                writes.push_back({OFF_LIGHT_STATE, sealPair(1), QStringLiteral("Индикатор: Вкл")});
        }
    }
    for (int i = 0; i < 6; ++i) {
        if (i >= base.buttons.size() || t.buttons[i] != base.buttons[i])
            writes.push_back({OFF_KEY_FUNCTION + i * 4, t.buttons[i], QStringLiteral("Кнопка %1").arg(i + 1)});
    }
    return {};
}

void readBattery(int fd, const QByteArray &bat, Snapshot &snap);

DeviceError fillSnapshot(Session &s, const QByteArray &ee, const QByteArray &hs, Snapshot &snap)
{
    DeviceError err = parseEeprom(ee, snap);
    if (!err.ok())
        return err;
    snap.hidrawPath = s.dev;
    snap.usbPid = s.pid;
    snap.cid = static_cast<quint8>(hs[9]);
    snap.mid = static_cast<quint8>(hs[10]);
    snap.deviceType = static_cast<quint8>(hs[11]);
    if (snap.batteryMv == 0 && snap.batteryPercent == 0) {
        const QByteArray bat = transfer(s.fd, buildPacket(CMD_BATTERY));
        readBattery(s.fd, bat, snap);
    }
    return {};
}

void readBattery(int fd, const QByteArray &bat, Snapshot &snap)
{
    if (bat.isEmpty())
        return;
    const int pct = static_cast<quint8>(bat[9]) == 1 ? static_cast<quint8>(bat[10]) : static_cast<quint8>(bat[5]);
    snap.batteryPercent = qBound(0, pct, 100);
    snap.batteryCharging = static_cast<quint8>(bat[6]) == 1;
    snap.batteryMv = (static_cast<quint8>(bat[7]) << 8) | static_cast<quint8>(bat[8]);
}

DeviceError writeAndVerify(int fd, const Write &w)
{
    if (w.payload.size() < 1 || w.payload.size() > 10)
        return {QStringLiteral("protocol"), QStringLiteral("Некорректная длина записи для %1").arg(w.label)};
    const QByteArray ack = transfer(fd, buildPacket(CMD_WRITE_FLASH, w.payload, w.addr, w.payload.size()));
    if (ack.isEmpty())
        return {QStringLiteral("asleep"), QStringLiteral("Таймаут записи «%1» — сдвиньте мышь и попробуйте снова.").arg(w.label)};
    const QByteArray verify = transfer(fd, buildPacket(CMD_READ_FLASH, QByteArray(), w.addr, w.payload.size()));
    if (verify.isEmpty() || verify.mid(5, w.payload.size()) != w.payload)
        return {QStringLiteral("protocol"), QStringLiteral("Проверка записи «%1» не совпала с прочитанными байтами.").arg(w.label)};
    return {};
}

} // namespace

QString stateDir()
{
    const QString p = QDir::homePath() + QStringLiteral("/.local/state/compx-delta");
    QDir().mkpath(p);
    return p;
}

QString factoryBackupPath() { return stateDir() + QStringLiteral("/eeprom-factory-20261023.bin"); }

QJsonObject snapshotToJson(const Snapshot &s)
{
    QJsonObject o;
    o[QStringLiteral("hidrawPath")] = s.hidrawPath;
    o[QStringLiteral("factoryAvailable")] = QFileInfo::exists(factoryBackupPath());
    o[QStringLiteral("usbPid")] = s.usbPid;
    o[QStringLiteral("cid")] = s.cid;
    o[QStringLiteral("mid")] = s.mid;
    o[QStringLiteral("deviceType")] = s.deviceType;
    o[QStringLiteral("connection")] = connectionLabel(s.deviceType);
    o[QStringLiteral("wired")] = isWired(s.usbPid) || s.deviceType == 2 || s.deviceType == 3;
    o[QStringLiteral("firmware")] = s.firmware;
    o[QStringLiteral("batteryPercent")] = s.batteryPercent;
    o[QStringLiteral("batteryCharging")] = s.batteryCharging;
    o[QStringLiteral("batteryMv")] = s.batteryMv;
    o[QStringLiteral("reportRate")] = s.reportRate;
    o[QStringLiteral("maxDpiStages")] = s.maxDpiStages;
    o[QStringLiteral("currentDpiStage")] = s.currentDpiStage;
    QJsonArray dpi, colors, buttons;
    for (int v : s.dpiStages)
        dpi.append(v);
    for (int c : s.dpiColors)
        colors.append(c);
    for (const QByteArray &b : s.buttons)
        buttons.append(QString::fromLatin1(b.toHex()));
    o[QStringLiteral("dpiStages")] = dpi;
    o[QStringLiteral("dpiColors")] = colors;
    o[QStringLiteral("lodCode")] = s.lodCode;
    o[QStringLiteral("debounceMs")] = s.debounceMs;
    o[QStringLiteral("motionSync")] = s.motionSync;
    o[QStringLiteral("angleSnap")] = s.angleSnap;
    o[QStringLiteral("ripple")] = s.ripple;
    o[QStringLiteral("sleepCode")] = s.sleepCode;
    o[QStringLiteral("sensorMode")] = s.sensorMode;
    o[QStringLiteral("perfState")] = s.perfState;
    o[QStringLiteral("perfTimeCode")] = s.perfTimeCode;
    o[QStringLiteral("turbo20k")] = s.turbo20k;
    o[QStringLiteral("lightMode")] = s.lightMode;
    o[QStringLiteral("lightBrightness")] = s.lightBrightness;
    o[QStringLiteral("lightSpeed")] = s.lightSpeed;
    o[QStringLiteral("buttons")] = buttons;
    o[QStringLiteral("rawEeprom")] = QString::fromLatin1(s.rawEeprom.toHex());
    return o;
}


void writeTrayIpcSnapshot(const Snapshot &snap)
{
    QString base = qEnvironmentVariable("XDG_RUNTIME_DIR");
    if (base.isEmpty())
        base = QStringLiteral("/tmp");
    const QString dir = base + QStringLiteral("/ardor-delta-tray");
    if (!QDir().mkpath(dir))
        return;
    QJsonObject o = snapshotToJson(snap);
    o[QStringLiteral("ts")] = static_cast<double>(QDateTime::currentMSecsSinceEpoch()) / 1000.0;
    QSaveFile f(dir + QStringLiteral("/snapshot.json"));
    if (!f.open(QIODevice::WriteOnly))
        return;
    f.setPermissions(QFileDevice::ReadOwner | QFileDevice::WriteOwner);
    f.write(QJsonDocument(o).toJson(QJsonDocument::Compact));
    f.commit();
}

bool snapshotFromJson(const QJsonObject &o, Snapshot &s)
{
    if (!o.contains(QStringLiteral("dpiStages")))
        return false;
    s = Snapshot{};
    s.hidrawPath = o.value(QStringLiteral("hidrawPath")).toString();
    s.usbPid = o.value(QStringLiteral("usbPid")).toInt();
    s.cid = o.value(QStringLiteral("cid")).toInt();
    s.mid = o.value(QStringLiteral("mid")).toInt();
    s.deviceType = o.value(QStringLiteral("deviceType")).toInt();
    s.firmware = o.value(QStringLiteral("firmware")).toString();
    s.batteryPercent = o.value(QStringLiteral("batteryPercent")).toInt();
    s.batteryCharging = o.value(QStringLiteral("batteryCharging")).toBool();
    s.batteryMv = o.value(QStringLiteral("batteryMv")).toInt();
    s.reportRate = o.value(QStringLiteral("reportRate")).toInt();
    s.maxDpiStages = o.value(QStringLiteral("maxDpiStages")).toInt();
    s.currentDpiStage = o.value(QStringLiteral("currentDpiStage")).toInt();
    for (const QJsonValue &v : o.value(QStringLiteral("dpiStages")).toArray())
        s.dpiStages.append(v.toInt());
    for (const QJsonValue &v : o.value(QStringLiteral("dpiColors")).toArray())
        s.dpiColors.append(v.toInt());
    s.lodCode = o.value(QStringLiteral("lodCode")).toInt();
    s.debounceMs = o.value(QStringLiteral("debounceMs")).toInt();
    s.motionSync = o.value(QStringLiteral("motionSync")).toBool();
    s.angleSnap = o.value(QStringLiteral("angleSnap")).toBool();
    s.ripple = o.value(QStringLiteral("ripple")).toBool();
    s.sleepCode = o.value(QStringLiteral("sleepCode")).toInt();
    s.sensorMode = o.value(QStringLiteral("sensorMode")).toInt();
    s.perfState = o.value(QStringLiteral("perfState")).toBool();
    s.perfTimeCode = o.value(QStringLiteral("perfTimeCode")).toInt();
    s.turbo20k = o.value(QStringLiteral("turbo20k")).toBool();
    s.lightMode = o.value(QStringLiteral("lightMode")).toInt();
    s.lightBrightness = o.value(QStringLiteral("lightBrightness")).toInt();
    s.lightSpeed = o.value(QStringLiteral("lightSpeed")).toInt();
    for (const QJsonValue &v : o.value(QStringLiteral("buttons")).toArray())
        s.buttons.append(QByteArray::fromHex(v.toString().toLatin1()));
    s.rawEeprom = QByteArray::fromHex(o.value(QStringLiteral("rawEeprom")).toString().toLatin1());
    if (s.rawEeprom.size() != 256)
        s.rawEeprom.clear();
    if (s.dpiStages.size() < DPI_MAX_STAGES_UI || s.dpiColors.size() != s.dpiStages.size() || s.buttons.size() != 6)
        return false;
    if (s.dpiStages.size() > DPI_MAX_STAGES_UI) {
        s.dpiStages = s.dpiStages.mid(0, DPI_MAX_STAGES_UI);
        s.dpiColors = s.dpiColors.mid(0, DPI_MAX_STAGES_UI);
    }
    return true;
}

Config configFromSnapshot(const Snapshot &s)
{
    Config c;
    c.reportRate = s.reportRate;
    c.maxDpiStages = s.maxDpiStages;
    c.currentDpiStage = s.currentDpiStage;
    c.dpiStages = s.dpiStages;
    c.dpiColors = s.dpiColors;
    c.lodCode = s.lodCode;
    c.debounceMs = s.debounceMs;
    c.motionSync = s.motionSync;
    c.angleSnap = s.angleSnap;
    c.ripple = s.ripple;
    c.sleepCode = s.sleepCode;
    c.sensorMode = s.sensorMode;
    c.perfState = s.perfState;
    c.perfTimeCode = s.perfTimeCode;
    c.turbo20k = s.turbo20k;
    c.lightMode = s.lightMode;
    c.lightBrightness = s.lightBrightness;
    c.lightSpeed = s.lightSpeed;
    c.buttons = s.buttons;
    return c;
}

DeviceError configFromJson(const QJsonObject &o, const Snapshot &base, Config &c)
{
    c = configFromSnapshot(base);
    auto num = [&o](const char *k, int def) { return o.contains(QLatin1String(k)) ? o.value(QLatin1String(k)).toInt(def) : def; };
    auto flag = [&o](const char *k, bool def) { return o.contains(QLatin1String(k)) ? o.value(QLatin1String(k)).toBool(def) : def; };
    c.reportRate = num("reportRate", c.reportRate);
    c.maxDpiStages = num("maxDpiStages", c.maxDpiStages);
    c.currentDpiStage = num("currentDpiStage", c.currentDpiStage);
    c.lodCode = num("lodCode", c.lodCode);
    c.debounceMs = num("debounceMs", c.debounceMs);
    c.motionSync = flag("motionSync", c.motionSync);
    c.angleSnap = flag("angleSnap", c.angleSnap);
    c.ripple = flag("ripple", c.ripple);
    c.sleepCode = num("sleepCode", c.sleepCode);
    c.sensorMode = num("sensorMode", c.sensorMode);
    c.perfState = flag("perfState", c.perfState);
    c.perfTimeCode = num("perfTimeCode", c.perfTimeCode);
    c.turbo20k = flag("turbo20k", c.turbo20k);
    c.lightMode = num("lightMode", c.lightMode);
    c.lightBrightness = num("lightBrightness", c.lightBrightness);
    c.lightSpeed = num("lightSpeed", c.lightSpeed);
    if (o.contains(QStringLiteral("dpiStages"))) {
        c.dpiStages.clear();
        for (const QJsonValue &v : o.value(QStringLiteral("dpiStages")).toArray())
            c.dpiStages.append(v.toInt());
    }
    if (o.contains(QStringLiteral("dpiColors"))) {
        c.dpiColors.clear();
        for (const QJsonValue &v : o.value(QStringLiteral("dpiColors")).toArray())
            c.dpiColors.append(v.toInt());
    }
    if (o.contains(QStringLiteral("buttons"))) {
        c.buttons.clear();
        for (const QJsonValue &v : o.value(QStringLiteral("buttons")).toArray())
            c.buttons.append(QByteArray::fromHex(v.toString().toLatin1()));
    }
    while (c.dpiStages.size() < DPI_MAX_STAGES_UI)
        c.dpiStages.append(base.dpiStages.value(c.dpiStages.size(), 1000));
    while (c.dpiColors.size() < DPI_MAX_STAGES_UI)
        c.dpiColors.append(base.dpiColors.value(c.dpiColors.size(), 0xFFFFFF));
    return {};
}

DeviceError readSnapshot(Snapshot &out)
{
    HidLock lock;
    Session s;
    DeviceError err = openSession(s);
    if (!err.ok())
        return err;
    Snapshot snap;
    snap.firmware = QStringLiteral("v2.18");
    const QByteArray bat = transfer(s.fd, buildPacket(CMD_BATTERY));
    readBattery(s.fd, bat, snap);
    const QByteArray fw = transfer(s.fd, buildPacket(CMD_READ_VERSION), 4, 200);
    if (!fw.isEmpty())
        snap.firmware = QStringLiteral("v%1.%2").arg(static_cast<quint8>(fw[5])).arg(static_cast<quint8>(fw[6]), 2, 16, QLatin1Char('0'));
    QByteArray ee;
    err = readEepromLocked(s.fd, ee);
    if (!err.ok())
        return err;
    const QString fb = factoryBackupPath();
    if (!QFileInfo::exists(fb)) {
        QFile f(fb);
        if (f.open(QIODevice::WriteOnly)) {
            f.write(ee);
            f.close();
        }
    }
    err = fillSnapshot(s, ee, s.hs, snap);
    if (!err.ok())
        return err;
    snap.firmware = snap.firmware.isEmpty() ? QStringLiteral("v2.18") : snap.firmware;
    out = snap;
    return {};
}

DeviceError readTraySnapshot(Snapshot &out, const QByteArray &cachedEeprom, const QString &cachedFirmware,
                             bool forceFull, bool manual)
{
    QString dev;
    int pid = 0;
    if (!findHidrawNode(dev, pid))
        return {QStringLiteral("not_found"), QStringLiteral("Устройство Ardor Delta не найдено")};
    const QByteArray devBytes = dev.toLocal8Bit();
    if (::access(devBytes.constData(), R_OK | W_OK) != 0)
        return {QStringLiteral("no_access"), QStringLiteral("Нет прав доступа к %1").arg(dev)};
    HidLock lock(!manual);
    if (!lock.isLocked())
        return {QStringLiteral("busy"), QStringLiteral("Устройство занято другим запросом")};

    const int fd = ::open(devBytes.constData(), O_RDWR | O_NONBLOCK);
    if (fd < 0)
        return {QStringLiteral("no_access"), QStringLiteral("Не удалось открыть %1").arg(dev)};
    struct Closer {
        int fd;
        ~Closer() { ::close(fd); }
    } closer{fd};

    const int tries = manual ? 3 : 1;
    const int window = manual ? 140 : 50;
    QByteArray rnd(8, '\0');
    for (int i = 0; i < 4; ++i)
        rnd[i] = static_cast<char>(QRandomGenerator::global()->bounded(256));
    const QByteArray hs = transfer(fd, buildPacket(CMD_ENCRYPT, rnd), tries, window);
    if (hs.isEmpty())
        return {QStringLiteral("asleep"), QStringLiteral("Мышь в режиме сна")};

    const int cid = static_cast<quint8>(hs[9]);
    const int mid = static_cast<quint8>(hs[10]);
    const int devType = static_cast<quint8>(hs[11]);
    const bool wired = isWired(pid) || devType == 2 || devType == 3;

    const QByteArray bat = transfer(fd, buildPacket(CMD_BATTERY), tries, window);
    if (bat.isEmpty())
        return {QStringLiteral("asleep"), QStringLiteral("Мышь в режиме сна")};
    const int rawPct = static_cast<quint8>(bat[9]) == 1 ? static_cast<quint8>(bat[10]) : static_cast<quint8>(bat[5]);
    const int pct = qBound(0, rawPct, 100);
    const bool charging = static_cast<quint8>(bat[6]) == 1;
    const int mv = (static_cast<quint8>(bat[7]) << 8) | static_cast<quint8>(bat[8]);
    if (!wired && pct == 0 && mv == 0)
        return {QStringLiteral("asleep"), QStringLiteral("Мышь в режиме сна")};

    const QByteArray head10 = transfer(fd, buildPacket(CMD_READ_FLASH, QByteArray(), 0, 10), tries, window);
    if (head10.isEmpty())
        return {QStringLiteral("asleep"), QStringLiteral("Мышь в режиме сна")};

    QString firmware = cachedFirmware.isEmpty() ? QStringLiteral("v2.18") : cachedFirmware;
    QByteArray ee;
    if (cachedEeprom.size() != EEPROM_SIZE || forceFull) {
        const QByteArray fw = transfer(fd, buildPacket(CMD_READ_VERSION), 2, 100);
        if (!fw.isEmpty())
            firmware = QStringLiteral("v%1.%2").arg(static_cast<quint8>(fw[5])).arg(static_cast<quint8>(fw[6]), 2, 16, QLatin1Char('0'));
        ee = head10.mid(5, 10);
        for (int addr = 10; addr < EEPROM_SIZE; addr += 10) {
            const int len = qMin(10, EEPROM_SIZE - addr);
            const QByteArray rep = transfer(fd, buildPacket(CMD_READ_FLASH, QByteArray(), addr, len), 2, 100);
            if (rep.isEmpty())
                return {QStringLiteral("asleep"), QStringLiteral("Мышь в режиме сна")};
            ee.append(rep.mid(5, len));
        }
    } else {
        ee = cachedEeprom;
        ee.replace(0, 10, head10.mid(5, 10));
    }

    Snapshot snap;
    DeviceError err = parseEeprom(ee, snap);
    if (!err.ok()) {
        if (!forceFull && cachedEeprom.size() == EEPROM_SIZE)
            return {QStringLiteral("asleep"), QStringLiteral("Кэш EEPROM устарел")};
        return err;
    }
    snap.hidrawPath = dev;
    snap.usbPid = pid;
    snap.cid = cid;
    snap.mid = mid;
    snap.deviceType = devType;
    snap.firmware = firmware;
    snap.batteryPercent = pct;
    snap.batteryCharging = charging;
    snap.batteryMv = mv;
    out = snap;
    return {};
}

DeviceError readBatteryQuick(int &pct, bool &charging, int &mv, QString &connection)
{
    HidLock lock;
    Session s;
    DeviceError err = openSession(s);
    if (!err.ok())
        return err;
    const QByteArray bat = transfer(s.fd, buildPacket(CMD_BATTERY));
    if (bat.isEmpty())
        return {QStringLiteral("asleep"), QStringLiteral("Не удалось прочитать заряд батареи (мышь спит).")};
    const int p = static_cast<quint8>(bat[9]) == 1 ? static_cast<quint8>(bat[10]) : static_cast<quint8>(bat[5]);
    pct = qBound(0, p, 100);
    charging = static_cast<quint8>(bat[6]) == 1;
    mv = (static_cast<quint8>(bat[7]) << 8) | static_cast<quint8>(bat[8]);
    connection = connectionLabel(static_cast<quint8>(s.hs[11]));
    return {};
}

DeviceError applyConfig(const Config &target, Snapshot &out, int &writesCount)
{
    HidLock lock;
    Session s;
    DeviceError err = openSession(s);
    if (!err.ok())
        return err;

    QByteArray ee;
    err = readEepromLocked(s.fd, ee);
    if (!err.ok())
        return err;
    Snapshot base;
    err = fillSnapshot(s, ee, s.hs, base);
    if (!err.ok())
        return err;

    QVector<Write> writes;
    err = computeWrites(base, target, writes);
    if (!err.ok())
        return err;
    writesCount = writes.size();
    if (writes.isEmpty()) {
        out = base;
        return {};
    }

    const QString fb = factoryBackupPath();
    if (!QFileInfo::exists(fb)) {
        QFile f(fb);
        if (f.open(QIODevice::WriteOnly)) {
            f.write(ee);
            f.close();
        }
    }
    for (const Write &w : writes) {
        err = writeAndVerify(s.fd, w);
        if (!err.ok())
            return err;
    }

    QByteArray eeNew;
    err = readEepromLocked(s.fd, eeNew);
    if (!err.ok())
        return err;
    Snapshot snap;
    err = fillSnapshot(s, eeNew, s.hs, snap);
    if (!err.ok())
        return err;
    snap.firmware = base.firmware;
    const QByteArray bat = transfer(s.fd, buildPacket(CMD_BATTERY));
    if (!bat.isEmpty())
        readBattery(s.fd, bat, snap);
    else {
        snap.batteryPercent = base.batteryPercent;
        snap.batteryCharging = base.batteryCharging;
        snap.batteryMv = base.batteryMv;
    }
    out = snap;
    return {};
}

DeviceError saveBackup(const QString &customPath, QString &outPath, Snapshot &snap)
{
    DeviceError err = readSnapshot(snap);
    if (!err.ok())
        return err;
    if (!customPath.isEmpty()) {
        outPath = QFileInfo(customPath).absoluteFilePath();
        QDir().mkpath(QFileInfo(outPath).absolutePath());
    } else {
        const QString stamp = QDateTime::currentDateTime().toString(QStringLiteral("yyyyMMdd-HHmmss"));
        outPath = stateDir() + QStringLiteral("/eeprom-backup-%1.bin").arg(stamp);
    }
    QFile f(outPath);
    if (!f.open(QIODevice::WriteOnly))
        return {QStringLiteral("io"), QStringLiteral("Не удалось записать бэкап: %1").arg(outPath)};
    f.write(snap.rawEeprom);
    f.close();
    return {};
}

DeviceError restoreBackup(const QString &path, Snapshot &out, int &writesCount)
{
    const QString p = path.isEmpty() ? factoryBackupPath() : path;
    QFile f(p);
    if (!f.exists())
        return {QStringLiteral("not_found"), QStringLiteral("Файл резервной копии не найден: %1").arg(p)};
    if (!f.open(QIODevice::ReadOnly))
        return {QStringLiteral("io"), QStringLiteral("Не удалось открыть файл: %1").arg(p)};
    const QByteArray raw = f.readAll();
    if (raw.size() != EEPROM_SIZE)
        return {QStringLiteral("invalid"), QStringLiteral("Некорректный размер дампа (%1 байт, ожидалось %2)").arg(raw.size()).arg(EEPROM_SIZE)};
    Snapshot targetSnap;
    DeviceError err = parseEeprom(raw, targetSnap);
    if (!err.ok())
        return err;
    const Config cfg = configFromSnapshot(targetSnap);
    return applyConfig(cfg, out, writesCount);
}
