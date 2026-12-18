// SPDX-License-Identifier: GPL-3.0-or-later
//
// StatusNotifierItem + DBusMenu tray agent. Polls the mouse, exposes quick
// actions and sends low/critical battery notifications.

#include "Protocol.h"

#include <QCoreApplication>
#include <QDBusArgument>
#include <QDBusConnection>
#include <QDBusError>
#include <QDBusMessage>
#include <QDBusMetaType>
#include <QDBusPendingCall>
#include <QDBusVariant>
#include <QDBusVirtualObject>
#include <QDBusServiceWatcher>
#include <QDir>
#include <QFile>
#include <QElapsedTimer>
#include <QFileInfo>
#include <QFileSystemWatcher>
#include <QJsonDocument>
#include <QJsonObject>
#include <QLocalSocket>
#include <QSaveFile>
#include <QMap>
#include <QProcess>
#include <QStandardPaths>
#include <QSocketNotifier>
#include <QTimer>
#include <functional>
#include <fcntl.h>
#include <sys/file.h>
#include <sys/socket.h>
#include <sys/stat.h>
#include <linux/netlink.h>
#include <unistd.h>

struct GroupProperty {
    int id = 0;
    QVariantMap props;
};
QDBusArgument &operator<<(QDBusArgument &a, const GroupProperty &p)
{
    a.beginStructure();
    a << p.id << p.props;
    a.endStructure();
    return a;
}
const QDBusArgument &operator>>(const QDBusArgument &a, GroupProperty &p)
{
    a.beginStructure();
    a >> p.id >> p.props;
    a.endStructure();
    return a;
}
Q_DECLARE_METATYPE(GroupProperty)

namespace {

struct TrayIconPixmap {
    int width = 0;
    int height = 0;
    QByteArray bytes;
};
using TrayPixmapList = QList<TrayIconPixmap>;


struct TrayToolTip {
    QString iconName;
    TrayPixmapList pixmaps;
    QString title;
    QString body;
};

QDBusArgument &operator<<(QDBusArgument &a, const TrayIconPixmap &p)
{
    a.beginStructure();
    a << p.width << p.height << p.bytes;
    a.endStructure();
    return a;
}
const QDBusArgument &operator>>(const QDBusArgument &a, TrayIconPixmap &p)
{
    a.beginStructure();
    a >> p.width >> p.height >> p.bytes;
    a.endStructure();
    return a;
}
QDBusArgument &operator<<(QDBusArgument &a, const TrayToolTip &t)
{
    a.beginStructure();
    a << t.iconName << t.pixmaps << t.title << t.body;
    a.endStructure();
    return a;
}
const QDBusArgument &operator>>(const QDBusArgument &a, TrayToolTip &t)
{
    a.beginStructure();
    a >> t.iconName >> t.pixmaps >> t.title >> t.body;
    a.endStructure();
    return a;
}

struct MenuNode {
    int id = 0;
    QString label;
    bool enabled = true;
    QString type; // empty, "separator"
    QString toggleType; // "radio", "check"
    bool checked = false;
    QString action;
    int actionValue = 0;
    QList<int> children;
};

QString settingsFile()
{
    QString base = qEnvironmentVariable("XDG_CONFIG_HOME");
    if (base.isEmpty())
        base = qEnvironmentVariable("HOME", QStringLiteral("/tmp")) + QStringLiteral("/.config");
    return base + QStringLiteral("/ardor-delta/settings.json");
}

bool englishLanguage()
{
    QFile f(settingsFile());
    if (!f.open(QIODevice::ReadOnly))
        return false;
    const QJsonDocument d = QJsonDocument::fromJson(f.readAll());
    return d.object().value(QStringLiteral("language")).toString() == QStringLiteral("en");
}

QString trRu(bool en, const char *text)
{
    if (!en)
        return QString::fromUtf8(text);
    static const QMap<QString, QString> enMap = {
        {QStringLiteral("Статус"), QStringLiteral("Status")},
        {QStringLiteral("USB-C"), QStringLiteral("USB-C")},
        {QStringLiteral("2.4 ГГц"), QStringLiteral("2.4 GHz")},
        {QStringLiteral("Зарядка"), QStringLiteral("Charging")},
        {QStringLiteral("Разрядка"), QStringLiteral("Discharging")},
        {QStringLiteral("Сон"), QStringLiteral("Sleep")},
        {QStringLiteral("Открыть софт Ardor Delta"), QStringLiteral("Open Ardor Delta")},
        {QStringLiteral("10с"), QStringLiteral("10s")},
        {QStringLiteral("30с"), QStringLiteral("30s")},
        {QStringLiteral("1м"), QStringLiteral("1m")},
        {QStringLiteral("2м"), QStringLiteral("2m")},
        {QStringLiteral("5м"), QStringLiteral("5m")},
        {QStringLiteral("10м"), QStringLiteral("10m")},
        {QStringLiteral("15м"), QStringLiteral("15m")},
        {QStringLiteral("30м"), QStringLiteral("30m")},
        {QStringLiteral("Сдвиньте мышь для чтения"), QStringLiteral("Move the mouse to read")},
        {QStringLiteral("Подключите кабель USB-C или 2.4G-приёмник"), QStringLiteral("Connect USB-C or the 2.4G receiver")},
        {QStringLiteral("Подключите USB или 2.4G-приёмник"), QStringLiteral("Connect USB or the 2.4G receiver")},
        {QStringLiteral("Сдвиньте мышь"), QStringLiteral("Move mouse")},
        {QStringLiteral("Подключите USB"), QStringLiteral("Connect USB")},
        {QStringLiteral("Открыть Ardor Delta"), QStringLiteral("Open Ardor Delta")},
        {QStringLiteral("Не удалось применить настройку"), QStringLiteral("Failed to apply setting")},
        {QStringLiteral("Обновить статус"), QStringLiteral("Refresh status")},
        {QStringLiteral("Ступень DPI"), QStringLiteral("DPI stage")},
        {QStringLiteral("Частота опроса"), QStringLiteral("Polling rate")},
        {QStringLiteral("Пиковый режим"), QStringLiteral("Peak mode")},
        {QStringLiteral("Фиксация 20 000 FPS (Turbo Scan)"), QStringLiteral("Fix at 20,000 FPS (Turbo Scan)")},
        {QStringLiteral("Световой индикатор"), QStringLiteral("DPI stage LED")},
        {QStringLiteral("Выкл"), QStringLiteral("Off")},
        {QStringLiteral("Постоянно"), QStringLiteral("Steady")},
        {QStringLiteral("Дыхание"), QStringLiteral("Breathing")},
        {QStringLiteral("Яркость"), QStringLiteral("Brightness")},
        {QStringLiteral("Скорость"), QStringLiteral("Speed")},
        {QStringLiteral("Завершить агент трея"), QStringLiteral("Quit tray agent")},
        {QStringLiteral("Мышь в режиме сна"), QStringLiteral("Mouse is asleep")},
        {QStringLiteral("Слегка сдвиньте мышь и повторите обновление."), QStringLiteral("Move the mouse slightly and retry.")},
        {QStringLiteral("Критический заряд мыши"), QStringLiteral("Critical mouse battery")},
        {QStringLiteral("Низкий заряд мыши"), QStringLiteral("Low mouse battery")},
        {QStringLiteral("Подключите кабель USB-C."), QStringLiteral("Connect the USB-C cable.")},
        {QStringLiteral("Сон 2.4G"), QStringLiteral("Asleep 2.4G")},
        {QStringLiteral("Нет связи"), QStringLiteral("Disconnected")},
        {QStringLiteral("мВ"), QStringLiteral("mV")},
        {QStringLiteral("Вкл"), QStringLiteral("On")},
        {QStringLiteral("0.7 мм"), QStringLiteral("0.7 mm")},
        {QStringLiteral("1.0 мм"), QStringLiteral("1.0 mm")},
        {QStringLiteral("2.0 мм"), QStringLiteral("2.0 mm")},
        {QStringLiteral("Мышь и ресивер отключены"), QStringLiteral("Mouse and receiver disconnected")},
        {QStringLiteral("Нет прав доступа к /dev/hidraw*"), QStringLiteral("No access to /dev/hidraw*")},
        {QStringLiteral("Нет прав на hidraw"), QStringLiteral("No permission on hidraw")},
        {QStringLiteral("Проверьте udev-правило"), QStringLiteral("Check the udev rule")},
        {QStringLiteral("Устройство отключено"), QStringLiteral("Device disconnected")},
        {QStringLiteral("Мышь в режиме сна (сдвиньте для чтения)"), QStringLiteral("Mouse is asleep (move it to read)")},
        {QStringLiteral("Производительность"), QStringLiteral("Performance")},
        {QStringLiteral("Режим индикатора"), QStringLiteral("Indicator mode")},
        {QStringLiteral("Яркость индикатора"), QStringLiteral("Indicator brightness")},
        {QStringLiteral("Скорость дыхания"), QStringLiteral("Breathing speed")},
        {QStringLiteral("Напряжение "), QStringLiteral("Voltage ")},
        {QStringLiteral("Осталось "), QStringLiteral("Remaining ")}
    };
    const QString key = QString::fromUtf8(text);
    return enMap.value(key, key);
}

QString connectionText(const Snapshot &s)
{
    switch (s.deviceType) {
    case 0: return QStringLiteral("2.4 ГГц (1K)");
    case 1: return QStringLiteral("2.4 ГГц (4K)");
    case 2: return QStringLiteral("USB-C кабель (1K)");
    case 3: return QStringLiteral("USB-C кабель (8K)");
    case 4: return QStringLiteral("2.4 ГГц (2K)");
    case 5: return QStringLiteral("2.4 ГГц (8K)");
    default: return QStringLiteral("2.4 ГГц");
    }
}


QString trayRuntimeDir()
{
    QString base = qEnvironmentVariable("XDG_RUNTIME_DIR");
    if (base.isEmpty())
        base = QStringLiteral("/tmp");
    return base + QStringLiteral("/ardor-delta-tray");
}

void writeRuntimeIcons(const QString &dir)
{
    QDir().mkpath(dir);
    static const QByteArray ring = "M12 1.5 C16.42 1.5 20 5.08 20 9.5 V14.5 C20 18.92 16.42 22.5 12 22.5 C7.58 22.5 4 18.92 4 14.5 V9.5 C4 5.08 7.58 1.5 12 1.5 Z M12 3.7 C8.8 3.7 6.2 6.3 6.2 9.5 V14.5 C6.2 17.7 8.8 20.3 12 20.3 C15.2 20.3 17.8 17.7 17.8 14.5 V9.5 C17.8 6.3 15.2 3.7 12 3.7 Z";
    static const QByteArray wheel = "M11 5.0 A1 1 0 0 1 13 5.0 V8.2 A1 1 0 0 1 11 8.2 Z";
    static const QByteArray syncArrow = "M12 7.6 C9.57 7.6 7.6 9.57 7.6 12 C7.6 14.43 9.57 16.4 12 16.4 C13.75 16.4 15.26 15.37 15.96 13.88 L14.15 13.15 C13.76 13.95 12.95 14.5 12 14.5 C10.62 14.5 9.5 13.38 9.5 12 C9.5 10.62 10.62 9.5 12 9.5 C12.68 9.5 13.29 9.77 13.73 10.22 L12.1 11.85 H16.3 V7.65 L14.95 9.0 C14.18 8.14 13.15 7.6 12 7.6 Z";
    const QString base = QStringLiteral("#7AA2F7");
    const QString low = QStringLiteral("#F38BA8");
    const QString chg = QStringLiteral("#A6E3A1");
    auto svg = [](const QString &inner) {
        return QStringLiteral("<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\">%1</svg>\n").arg(inner);
    };
    const QString mouse = QStringLiteral("<path fill=\"%1\" fill-rule=\"evenodd\" d=\"%2\"/>").arg(base, QString::fromLatin1(ring));
    const QString wheelPath = QStringLiteral("<path fill=\"%1\" d=\"%2\"/>").arg(base, QString::fromLatin1(wheel));
    auto bar = [&](int y) { return QStringLiteral("<rect x=\"8.2\" y=\"%1\" width=\"7.6\" height=\"2.1\" rx=\"1\" fill=\"%2\"/>").arg(y).arg(base); };
    QMap<QString, QString> icons;
    icons[QStringLiteral("ardor-delta-sync")] = svg(mouse + QStringLiteral("<path fill=\"%1\" d=\"%2\"/>").arg(base, QString::fromLatin1(syncArrow)));
    icons[QStringLiteral("ardor-delta-bat3")] = svg(mouse + wheelPath + bar(10.2) + bar(13.4) + bar(16.6));
    icons[QStringLiteral("ardor-delta-bat2")] = svg(mouse + wheelPath + bar(13.4) + bar(16.6));
    icons[QStringLiteral("ardor-delta-bat1")] = svg(mouse + wheelPath + bar(16.6));
    icons[QStringLiteral("ardor-delta-low")] = svg(QStringLiteral("<path fill=\"%1\" fill-rule=\"evenodd\" d=\"%2\"/><rect x=\"10.8\" y=\"6.8\" width=\"2.4\" height=\"6.8\" rx=\"1.2\" fill=\"%1\"/><circle cx=\"12\" cy=\"16.8\" r=\"1.5\" fill=\"%1\"/>").arg(low, QString::fromLatin1(ring)));
    icons[QStringLiteral("ardor-delta-chg")] = svg(QStringLiteral("<path fill=\"%1\" fill-rule=\"evenodd\" d=\"%2\"/><path fill=\"%1\" d=\"M13.2 5.8 L8.6 12.6 H11.7 L10.6 18.2 L15.4 11.4 H12.3 Z\"/>").arg(chg, QString::fromLatin1(ring)));
    icons[QStringLiteral("ardor-delta-sleep")] = svg(mouse + wheelPath + QStringLiteral("<path fill=\"%1\" d=\"M13.8 10.6 A4.2 4.2 0 1 0 15.6 16.2 A3.3 3.3 0 1 1 13.8 10.6 Z\"/>").arg(base));
    for (auto it = icons.cbegin(); it != icons.cend(); ++it) {
        QSaveFile f(dir + QLatin1Char('/') + it.key() + QStringLiteral(".svg"));
        if (f.open(QIODevice::WriteOnly)) {
            f.write(it.value().toUtf8());
            f.commit();
        }
    }
}

QString hyprlandSocket()
{
    QString sig = qEnvironmentVariable("HYPRLAND_INSTANCE_SIGNATURE");
    QString base = qEnvironmentVariable("XDG_RUNTIME_DIR");
    if (base.isEmpty())
        base = QStringLiteral("/run/user/%1").arg(getuid());
    if (!sig.isEmpty()) {
        const QString p = base + QStringLiteral("/hypr/%1/.socket.sock").arg(sig);
        if (QFileInfo::exists(p))
            return p;
    }
    QDir d(base + QStringLiteral("/hypr"));
    const QStringList entries = d.entryList(QDir::Dirs | QDir::NoDotAndDotDot, QDir::Time);
    for (const QString &e : entries) {
        const QString p = d.filePath(e + QStringLiteral("/.socket.sock"));
        if (QFileInfo::exists(p))
            return p;
    }
    return {};
}

bool hyprlandFullscreen()
{
    const QString path = hyprlandSocket();
    if (path.isEmpty())
        return false;
    QLocalSocket s;
    s.connectToServer(path);
    if (!s.waitForConnected(80))
        return false;
    s.write("j/activewindow");
    s.flush();
    QByteArray data;
    while (s.waitForReadyRead(80))
        data += s.readAll();
    data += s.readAll();
    const QJsonDocument d = QJsonDocument::fromJson(data);
    const QJsonValue fs = d.object().value(QStringLiteral("fullscreen"));
    return fs.isBool() ? fs.toBool() : fs.toInt(0) >= 2;
}

class TrayAgent : public QDBusVirtualObject {
public:
    TrayAgent(QObject *parent, int intervalSec, bool en)
        : QDBusVirtualObject(parent), m_interval(intervalSec), m_en(en) { }

    bool m_en;

    int pollInterval() const { return m_interval; }

    QDBusConnection *bus() const { return m_bus; }

    void start(QDBusConnection *bus)
    {
        m_bus = bus;
        m_iconDir = trayRuntimeDir();
        writeRuntimeIcons(m_iconDir);
        m_iconName = selectIcon();
        setupIpcWatch();
        applyIpcSnapshot();
        setupUeventWatch();
        rebuild();
        m_clock.start();
        QObject::connect(&m_poll, &QTimer::timeout, this, [this]() {
            if (!hyprlandFullscreen())
                poll(false);
        });
        m_poll.start(m_interval * 1000);
        QTimer::singleShot(50, this, [this]() { poll(false, true); });
        m_settingsTimer.setInterval(2500);
        QObject::connect(&m_settingsTimer, &QTimer::timeout, this, [this]() {
            const bool en = englishLanguage();
            if (en != m_en) {
                m_en = en;
                rebuild();
            }
        });
        m_settingsTimer.start();
    }

    QString introspect(const QString &path) const override
    {
        if (path.startsWith(QStringLiteral("/MenuBar")))
            return QStringLiteral("<node><interface name=\"com.canonical.dbusmenu\">"
                "<property name=\"Version\" type=\"u\" access=\"read\"/>"
                "<property name=\"TextDirection\" type=\"s\" access=\"read\"/>"
                "<property name=\"Status\" type=\"s\" access=\"read\"/>"
                "<property name=\"IconThemePath\" type=\"as\" access=\"read\"/>"
                "<method name=\"GetLayout\"><arg type=\"i\" direction=\"in\"/><arg type=\"i\" direction=\"in\"/><arg type=\"as\" direction=\"in\"/><arg type=\"u\" direction=\"out\"/><arg type=\"(ia{sv}av)\" direction=\"out\"/></method>"
                "<method name=\"GetGroupProperties\"><arg type=\"ai\" direction=\"in\"/><arg type=\"as\" direction=\"in\"/><arg type=\"a(ia{sv})\" direction=\"out\"/></method>"
                "<method name=\"GetProperty\"><arg type=\"i\" direction=\"in\"/><arg type=\"s\" direction=\"in\"/><arg type=\"v\" direction=\"out\"/></method>"
                "<method name=\"Event\"><arg type=\"i\" direction=\"in\"/><arg type=\"s\" direction=\"in\"/><arg type=\"v\" direction=\"in\"/><arg type=\"u\" direction=\"in\"/></method>"
                "<method name=\"EventGroup\"><arg type=\"a(isvu)\" direction=\"in\"/><arg type=\"ai\" direction=\"out\"/></method>"
                "<method name=\"AboutToShow\"><arg type=\"i\" direction=\"in\"/><arg type=\"b\" direction=\"out\"/></method>"
                "<method name=\"AboutToShowGroup\"><arg type=\"ai\" direction=\"in\"/><arg type=\"ai\" direction=\"out\"/><arg type=\"ai\" direction=\"out\"/></method>"
                "<signal name=\"ItemsPropertiesUpdated\"><arg type=\"a(ia{sv})\"/><arg type=\"a(ias)\"/></signal>"
                "<signal name=\"LayoutUpdated\"><arg type=\"u\"/><arg type=\"i\"/></signal>"
                "<signal name=\"ItemActivationRequested\"><arg type=\"i\"/><arg type=\"u\"/></signal>"
                "</interface></node>");
        return QStringLiteral("<node><interface name=\"org.kde.StatusNotifierItem\">"
            "<property name=\"Category\" type=\"s\" access=\"read\"/>"
            "<property name=\"Id\" type=\"s\" access=\"read\"/>"
            "<property name=\"Title\" type=\"s\" access=\"read\"/>"
            "<property name=\"Status\" type=\"s\" access=\"read\"/>"
            "<property name=\"WindowId\" type=\"i\" access=\"read\"/>"
            "<property name=\"IconName\" type=\"s\" access=\"read\"/>"
            "<property name=\"IconThemePath\" type=\"s\" access=\"read\"/>"
            "<property name=\"IconPixmap\" type=\"a(iiay)\" access=\"read\"/>"
            "<property name=\"AttentionIconName\" type=\"s\" access=\"read\"/>"
            "<property name=\"AttentionIconPixmap\" type=\"a(iiay)\" access=\"read\"/>"
            "<property name=\"OverlayIconName\" type=\"s\" access=\"read\"/>"
            "<property name=\"OverlayIconPixmap\" type=\"a(iiay)\" access=\"read\"/>"
            "<property name=\"ToolTip\" type=\"(sa(iiay)ss)\" access=\"read\"/>"
            "<property name=\"ItemIsMenu\" type=\"b\" access=\"read\"/>"
            "<property name=\"Menu\" type=\"o\" access=\"read\"/>"
            "<method name=\"ProvideXdgActivationToken\"><arg name=\"token\" type=\"s\" direction=\"in\"/></method>"
            "<method name=\"ContextMenu\"><arg type=\"i\" direction=\"in\"/><arg type=\"i\" direction=\"in\"/></method>"
            "<method name=\"Activate\"><arg type=\"i\" direction=\"in\"/><arg type=\"i\" direction=\"in\"/></method>"
            "<method name=\"SecondaryActivate\"><arg type=\"i\" direction=\"in\"/><arg type=\"i\" direction=\"in\"/></method>"
            "<method name=\"Scroll\"><arg type=\"i\" direction=\"in\"/><arg type=\"s\" direction=\"in\"/></method>"
            "<signal name=\"NewTitle\"/><signal name=\"NewIcon\"/><signal name=\"NewToolTip\"/><signal name=\"NewStatus\"><arg type=\"s\"/></signal>"
            "</interface></node>");
    }

    bool handleMessage(const QDBusMessage &message, const QDBusConnection &connection) override
    {
        const QString iface = message.interface();
        const QString member = message.member();
        if (message.path().startsWith(QStringLiteral("/MenuBar"))) {
            if (iface == QStringLiteral("org.freedesktop.DBus.Properties")) {
                if (member == QStringLiteral("Get"))
                    return sendProperty(message, connection, menuProperty(message.arguments().at(1).toString()));
                if (member == QStringLiteral("GetAll")) {
                    QVariantMap all;
                    for (const QString &k : {QStringLiteral("Version"), QStringLiteral("TextDirection"), QStringLiteral("Status"), QStringLiteral("IconThemePath")})
                        all[k] = menuProperty(k);
                    return connection.send(message.createReply(QVariant::fromValue(all)));
                }
            }
            if (iface == QStringLiteral("com.canonical.dbusmenu")) {
                if (member == QStringLiteral("GetLayout")) {
                    const int parent = message.arguments().value(0).toInt();
                    const int depth = message.arguments().value(1).toInt();
                    const QDBusArgument entry = layoutEntry(parent, depth);
                    return connection.send(message.createReply(QVariantList{QVariant::fromValue(static_cast<uint>(3)), QVariant::fromValue(entry)}));
                }
                if (member == QStringLiteral("GetGroupProperties")) {
                    QDBusArgument arr;
                    arr.beginArray(qMetaTypeId<GroupProperty>());
                    for (int id : qdbus_cast<QList<int>>(message.arguments().value(0))) {
                        if (!m_nodes.contains(id))
                            continue;
                        arr << GroupProperty{id, propertiesFor(id)};
                    }
                    arr.endArray();
                    return connection.send(message.createReply(QVariantList{QVariant::fromValue(arr)}));
                }
                if (member == QStringLiteral("GetProperty")) {
                    const int id = message.arguments().value(0).toInt();
                    const QString name = message.arguments().value(1).toString();
                    return connection.send(message.createReply(QVariant::fromValue(QDBusVariant(propertyFor(id, name)))));
                }
                if (member == QStringLiteral("Event")) {
                    const int id = message.arguments().value(0).toInt();
                    const QString event = message.arguments().value(1).toString();
                    if (event == QStringLiteral("clicked") && m_nodes.contains(id)) {
                        const MenuNode n = m_nodes.value(id);
                        if (!n.action.isEmpty())
                            QTimer::singleShot(0, this, [this, n]() { perform(n.action, n.actionValue); });
                    } else if (id == 0 && event == QStringLiteral("opened")) {
                        QTimer::singleShot(0, this, [this]() { hoverPoll(); });
                    }
                    connection.send(message.createReply());
                    return true;
                }
                if (member == QStringLiteral("EventGroup") || member == QStringLiteral("AboutToShowGroup")) {
                    QDBusArgument answers;
                    answers.beginArray(QDBusArgument::ArrayType);
                    answers.endArray();
                    if (member == QStringLiteral("EventGroup"))
                        return connection.send(message.createReply(QVariantList{QVariant::fromValue(answers)}));
                    QDBusArgument b;
                    b.beginArray(QDBusArgument::ArrayType);
                    b.endArray();
                    return connection.send(message.createReply(QVariantList{QVariant::fromValue(answers), QVariant::fromValue(answers)}));
                }
                if (member == QStringLiteral("AboutToShow")) {
                    if (message.arguments().value(0).toInt() == 0)
                        QTimer::singleShot(0, this, [this]() { hoverPoll(); });
                    return connection.send(message.createReply(QVariantList{false}));
                }
            }
            return true;
        }
        if (iface == QStringLiteral("org.freedesktop.DBus.Properties")) {
            if (member == QStringLiteral("Get"))
                return sendProperty(message, connection, itemProperty(message.arguments().at(1).toString()));
            if (member == QStringLiteral("GetAll")) {
                QVariantMap all;
                for (const QString &k : {QStringLiteral("Category"), QStringLiteral("Id"), QStringLiteral("Title"), QStringLiteral("Status"), QStringLiteral("WindowId"),
                                         QStringLiteral("IconName"), QStringLiteral("IconThemePath"), QStringLiteral("IconPixmap"), QStringLiteral("AttentionIconName"),
                                         QStringLiteral("AttentionIconPixmap"), QStringLiteral("OverlayIconName"), QStringLiteral("OverlayIconPixmap"), QStringLiteral("ToolTip"),
                                         QStringLiteral("ItemIsMenu"), QStringLiteral("Menu")})
                    all[k] = itemProperty(k);
                return connection.send(message.createReply(QVariant::fromValue(all)));
            }
        }
        if (iface == QStringLiteral("org.kde.StatusNotifierItem")) {
            if (member == QStringLiteral("ProvideXdgActivationToken")) {
                connection.send(message.createReply());
                return true;
            }
            if (member == QStringLiteral("Activate")) {
                connection.send(message.createReply());
                QTimer::singleShot(0, this, [this]() { openGui(); });
                return true;
            }
            if (member == QStringLiteral("SecondaryActivate") || member == QStringLiteral("ContextMenu") || member == QStringLiteral("Scroll")) {
                connection.send(message.createReply());
                if (member == QStringLiteral("ContextMenu"))
                    QTimer::singleShot(0, this, [this]() { poll(false); });
                else if (member == QStringLiteral("SecondaryActivate"))
                    QTimer::singleShot(0, this, [this]() { poll(true); });
                return true;
            }
        }
        if (message.path() == QStringLiteral("/StatusNotifierItem"))
            return connection.send(message.createErrorReply(QDBusError::UnknownMethod, QStringLiteral("Unknown method")));
        return true;
    }

private:
    QDBusConnection *m_bus = nullptr;
    int m_interval = 300;
    QTimer m_poll;
    QTimer m_settingsTimer;
    QTimer m_ipcTimer;
    QTimer m_ueventTimer;
    QFileSystemWatcher m_watcher;
    QSocketNotifier *m_netlinkNotifier = nullptr;
    int m_netlinkFd = -1;
    QString m_iconDir;
    QString m_iconName;
    bool m_syncing = false;
    bool m_ueventForceFull = false;
    QElapsedTimer m_clock;
    qint64 m_lastPollMono = -100000;
    qint64 m_lastAwakeMono = -100000;
    bool m_coldRetryDone = false;
    Snapshot m_snap;
    bool m_haveSnap = false;
    bool m_asleep = false;
    bool m_connected = false;
    bool m_busy = false;
    bool m_warned20 = false;
    bool m_warned10 = false;
    QMap<int, MenuNode> m_nodes;
    int m_nextId = 1;
    QString m_lastErrorCode;

    static bool sendProperty(const QDBusMessage &msg, const QDBusConnection &conn, const QVariant &value)
    {
        return conn.send(msg.createReply(QVariant::fromValue(QDBusVariant(value))));
    }

    QVariant menuProperty(const QString &name) const
    {
        if (name == QStringLiteral("Version"))
            return QVariant::fromValue(static_cast<uint>(3));
        if (name == QStringLiteral("TextDirection"))
            return QStringLiteral("ltr");
        if (name == QStringLiteral("Status"))
            return QStringLiteral("normal");
        if (name == QStringLiteral("IconThemePath"))
            return QStringList{};
        return QVariant();
    }

    QVariant itemProperty(const QString &name) const
    {
        if (name == QStringLiteral("Category"))
            return QStringLiteral("ApplicationStatus");
        if (name == QStringLiteral("Id"))
            return QStringLiteral("ardor-delta");
        if (name == QStringLiteral("Title"))
            return QStringLiteral("Ardor Delta");
        if (name == QStringLiteral("Status"))
            return (m_connected || m_asleep || m_haveSnap) ? QStringLiteral("Active") : QStringLiteral("Passive");
        if (name == QStringLiteral("WindowId"))
            return 0;
        if (name == QStringLiteral("IconName"))
            return m_iconName;
        if (name == QStringLiteral("IconThemePath"))
            return m_iconDir;
        if (name == QStringLiteral("AttentionIconName") || name == QStringLiteral("OverlayIconName"))
            return QString();
        if (name == QStringLiteral("IconPixmap") || name == QStringLiteral("AttentionIconPixmap") || name == QStringLiteral("OverlayIconPixmap"))
            return QVariant::fromValue(TrayPixmapList{});
        if (name == QStringLiteral("ToolTip"))
            return QVariant::fromValue(TrayToolTip{m_iconName, {}, QStringLiteral("Ardor Delta"), tooltipBody()});
        if (name == QStringLiteral("ItemIsMenu"))
            return false;
        if (name == QStringLiteral("Menu"))
            return QDBusObjectPath(QStringLiteral("/MenuBar"));
        return QVariant();
    }

    QString tooltipBody() const
    {
        if (m_asleep) {
            if (m_haveSnap && !m_snap.hidrawPath.isEmpty()) {
                const int dpi = m_snap.dpiStages.value(m_snap.currentDpiStage, 0);
                return labelRu(QStringLiteral("Сон 2.4G"))
                    + QStringLiteral(" · ~%1% · %2 %3 · %4 DPI · %5 %6 · LOD %7")
                          .arg(m_snap.batteryPercent)
                          .arg(m_snap.batteryMv).arg(labelRu(QStringLiteral("мВ")))
                          .arg(dpi)
                          .arg(m_snap.reportRate).arg(labelRu(QStringLiteral("Гц")))
                          .arg(lodLabel(m_snap.lodCode));
            }
            return labelRu(QStringLiteral("Мышь в режиме сна (сдвиньте для чтения)"));
        }
        if (!m_connected) {
            if (m_lastErrorCode == QStringLiteral("no_access"))
                return labelRu(QStringLiteral("Нет прав доступа к /dev/hidraw*"));
            return labelRu(QStringLiteral("Мышь и ресивер отключены"));
        }
        const int dpi = m_snap.dpiStages.value(m_snap.currentDpiStage, 0);
        const bool wired = (m_snap.usbPid == 0xF515 || m_snap.usbPid == 0xF5F6) || m_snap.deviceType == 2 || m_snap.deviceType == 3;
        const QString channel = wired ? QStringLiteral("USB") : QStringLiteral("2.4G");
        return QStringLiteral("%1 · %2% · %3 %4 · %5 DPI (%6/%7) · %8 %9 · LOD %10 · Sync %11 · %12")
            .arg(channel).arg(m_snap.batteryPercent)
            .arg(m_snap.batteryMv).arg(labelRu(QStringLiteral("мВ")))
            .arg(dpi).arg(m_snap.currentDpiStage + 1).arg(m_snap.maxDpiStages)
            .arg(m_snap.reportRate).arg(labelRu(QStringLiteral("Гц")))
            .arg(lodLabel(m_snap.lodCode))
            .arg(labelRu(m_snap.motionSync ? QStringLiteral("Вкл") : QStringLiteral("Выкл")))
            .arg(m_snap.firmware);
    }

    QString labelRu(const QString &ru) const
    {
        if (ru == QStringLiteral("Гц"))
            return m_en ? QStringLiteral("Hz") : ru;
        return trRu(m_en, ru.toUtf8().constData());
    }

    QVariantMap propertiesFor(int id) const
    {
        QVariantMap props;
        if (!m_nodes.contains(id))
            return props;
        const MenuNode n = m_nodes.value(id);
        if (id == 0) {
            props[QStringLiteral("children-display")] = QStringLiteral("submenu");
            return props;
        }
        if (n.type == QStringLiteral("separator")) {
            props[QStringLiteral("type")] = QStringLiteral("separator");
            return props;
        }
        props[QStringLiteral("label")] = QString(n.label).replace(QLatin1Char('_'), QStringLiteral("__"));
        if (!n.enabled)
            props[QStringLiteral("enabled")] = false;
        if (!n.children.isEmpty())
            props[QStringLiteral("children-display")] = QStringLiteral("submenu");
        if (!n.toggleType.isEmpty()) {
            props[QStringLiteral("toggle-type")] = n.toggleType;
            props[QStringLiteral("toggle-state")] = n.checked ? 1 : 0;
        }
        return props;
    }

    QVariant propertyFor(int id, const QString &name) const
    {
        const QVariantMap props = propertiesFor(id);
        if (props.contains(name))
            return props.value(name);
        if (name == QStringLiteral("enabled"))
            return true;
        if (name == QStringLiteral("visible"))
            return true;
        return QVariant();
    }

    QDBusArgument layoutEntry(int id, int depth) const
    {
        QDBusArgument out;
        out.beginStructure();
        out << id << propertiesFor(id);
        QVariantList kids;
        if (depth != 0) {
            for (int cid : m_nodes.value(id).children) {
                const QDBusArgument child = layoutEntry(cid, depth < 0 ? -1 : depth - 1);
                kids << QVariant::fromValue(child);
            }
        }
        out << kids;
        out.endStructure();
        return out;
    }

    int addNode(const MenuNode &node)
    {
        MenuNode n = node;
        n.id = m_nextId++;
        m_nodes[n.id] = n;
        return n.id;
    }

    int addChild(int parent, const MenuNode &node)
    {
        const int id = addNode(node);
        m_nodes[parent].children.append(id);
        return id;
    }

    QString sleepDurationLabel(int code) const
    {
        switch (code) {
        case 1: return labelRu(QStringLiteral("10с"));
        case 3: return labelRu(QStringLiteral("30с"));
        case 6: return labelRu(QStringLiteral("1м"));
        case 12: return labelRu(QStringLiteral("2м"));
        case 30: return labelRu(QStringLiteral("5м"));
        case 60: return labelRu(QStringLiteral("10м"));
        case 90: return labelRu(QStringLiteral("15м"));
        case 180: return labelRu(QStringLiteral("30м"));
        default: return labelRu(QStringLiteral("1м"));
        }
    }

    QString lodLabel(int code) const
    {
        switch (code) {
        case 1: return labelRu(QStringLiteral("1.0 мм"));
        case 2: return labelRu(QStringLiteral("2.0 мм"));
        default: return labelRu(QStringLiteral("0.7 мм"));
        }
    }

    static QString rateShort(int hz)
    {
        switch (hz) {
        case 1000: return QStringLiteral("1K");
        case 2000: return QStringLiteral("2K");
        case 4000: return QStringLiteral("4K");
        case 8000: return QStringLiteral("8K");
        default: return QString::number(hz);
        }
    }

    void rebuild()
    {
        m_nodes.clear();
        m_nextId = 1;
        m_nodes[0] = MenuNode{0, {}, true, {}, {}, false, {}, 0, {}};
        const int activeDpi = m_snap.dpiStages.value(m_snap.currentDpiStage, 0);
        const auto addSeparator = [this]() {
            addChild(0, MenuNode{0, {}, true, QStringLiteral("separator"), {}, false, {}, 0, {}});
        };
        const auto addOpenQuit = [this]() {
            addChild(0, MenuNode{0, labelRu(QStringLiteral("Открыть софт Ardor Delta")), true, {}, {}, false, QStringLiteral("open_gui"), 0, {}});
            addChild(0, MenuNode{0, labelRu(QStringLiteral("Завершить агент трея")), true, {}, {}, false, QStringLiteral("quit"), 0, {}});
        };

        if (!m_connected && !m_asleep) {
            if (m_lastErrorCode == QStringLiteral("no_access")) {
                addChild(0, MenuNode{0, labelRu(QStringLiteral("Нет прав на hidraw")), false, {}, {}, false, {}, 0, {}});
                addChild(0, MenuNode{0, labelRu(QStringLiteral("Проверьте udev-правило")), false, {}, {}, false, {}, 0, {}});
            } else {
                addChild(0, MenuNode{0, labelRu(QStringLiteral("Устройство отключено")), false, {}, {}, false, {}, 0, {}});
            }
            addSeparator();
            addOpenQuit();
        } else if (m_asleep) {
            if (m_haveSnap && !m_snap.hidrawPath.isEmpty()) {
                addChild(0, MenuNode{0, labelRu(QStringLiteral("Сон 2.4G")) + QStringLiteral(" · ~%1%").arg(m_snap.batteryPercent), false, {}, {}, false, {}, 0, {}});
                addChild(0, MenuNode{0, QStringLiteral("%1 DPI · %2 %3 · LOD %4").arg(activeDpi).arg(rateShort(m_snap.reportRate)).arg(labelRu(QStringLiteral("Гц"))).arg(lodLabel(m_snap.lodCode)), false, {}, {}, false, {}, 0, {}});
                addSeparator();
                const bool cacheReady = !m_busy;
                const int dpiMenu = addChild(0, MenuNode{0, labelRu(QStringLiteral("Ступень DPI")), cacheReady, {}, {}, false, {}, 0, {}});
                for (int i = 0; i < m_snap.maxDpiStages; ++i)
                    addChild(dpiMenu, MenuNode{0, QStringLiteral("%1 DPI").arg(m_snap.dpiStages.value(i, 0)), true, {}, QStringLiteral("radio"), m_snap.currentDpiStage == i, QStringLiteral("stage"), i, {}});
                const int rateMenu = addChild(0, MenuNode{0, labelRu(QStringLiteral("Частота опроса")), cacheReady, {}, {}, false, {}, 0, {}});
                for (int rate : {125, 250, 500, 1000, 2000, 4000, 8000})
                    addChild(rateMenu, MenuNode{0, rateShort(rate) + QStringLiteral(" ") + labelRu(QStringLiteral("Гц")), true, {}, QStringLiteral("radio"), m_snap.reportRate == rate, QStringLiteral("rate"), rate, {}});
                addSeparator();
            } else {
                addChild(0, MenuNode{0, labelRu(QStringLiteral("Сон 2.4G")), false, {}, {}, false, {}, 0, {}});
                addChild(0, MenuNode{0, labelRu(QStringLiteral("Сдвиньте мышь")), false, {}, {}, false, {}, 0, {}});
                addSeparator();
            }
            addOpenQuit();
        } else {
            const bool wired = (m_snap.usbPid == 0xF515 || m_snap.usbPid == 0xF5F6) || m_snap.deviceType == 2 || m_snap.deviceType == 3;
            const QString channel = wired ? QStringLiteral("USB") : labelRu(QStringLiteral("2.4 ГГц"));
            addChild(0, MenuNode{0, QStringLiteral("%1 · %2%%3 · %4 %5")
                    .arg(channel).arg(m_snap.batteryPercent)
                    .arg(m_snap.batteryCharging ? QStringLiteral(" ⚡") : QString())
                    .arg(m_snap.reportRate).arg(labelRu(QStringLiteral("Гц"))), false, {}, {}, false, {}, 0, {}});
            addChild(0, MenuNode{0, QStringLiteral("%1 DPI · %2 %3 · LOD %4")
                    .arg(activeDpi).arg(rateShort(m_snap.reportRate)).arg(labelRu(QStringLiteral("Гц"))).arg(lodLabel(m_snap.lodCode)), false, {}, {}, false, {}, 0, {}});
            addSeparator();

            const bool ready = m_connected && !m_asleep && !m_busy;
            const int dpiMenu = addChild(0, MenuNode{0, labelRu(QStringLiteral("Ступень DPI")), ready, {}, {}, false, {}, 0, {}});
            for (int i = 0; i < m_snap.maxDpiStages; ++i)
                addChild(dpiMenu, MenuNode{0, QStringLiteral("%1 DPI").arg(m_snap.dpiStages.value(i, 0)), true, {}, QStringLiteral("radio"), m_snap.currentDpiStage == i, QStringLiteral("stage"), i, {}});
            const int rateMenu = addChild(0, MenuNode{0, labelRu(QStringLiteral("Частота опроса")), ready, {}, {}, false, {}, 0, {}});
            for (int rate : {125, 250, 500, 1000, 2000, 4000, 8000})
                addChild(rateMenu, MenuNode{0, rateShort(rate) + QStringLiteral(" ") + labelRu(QStringLiteral("Гц")), true, {}, QStringLiteral("radio"), m_snap.reportRate == rate, QStringLiteral("rate"), rate, {}});

            const int perfMenu = addChild(0, MenuNode{0, labelRu(QStringLiteral("Производительность")), ready, {}, {}, false, {}, 0, {}});
            addChild(perfMenu, MenuNode{0, labelRu(QStringLiteral("Highest Performance")), true, {}, QStringLiteral("check"), m_snap.perfState, QStringLiteral("perf"), 1, {}});
            addChild(perfMenu, MenuNode{0, labelRu(QStringLiteral("Turbo Scan 20K FPS")), true, {}, QStringLiteral("check"), m_snap.turbo20k, QStringLiteral("turbo"), 1, {}});

            const int ledModeMenu = addChild(0, MenuNode{0, labelRu(QStringLiteral("Режим индикатора")), ready, {}, {}, false, {}, 0, {}});
            addChild(ledModeMenu, MenuNode{0, labelRu(QStringLiteral("Выкл")), true, {}, QStringLiteral("radio"), m_snap.lightMode == 0, QStringLiteral("light_mode"), 0, {}});
            addChild(ledModeMenu, MenuNode{0, labelRu(QStringLiteral("Постоянно")), true, {}, QStringLiteral("radio"), m_snap.lightMode == 1, QStringLiteral("light_mode"), 1, {}});
            addChild(ledModeMenu, MenuNode{0, labelRu(QStringLiteral("Дыхание")), true, {}, QStringLiteral("radio"), m_snap.lightMode == 2, QStringLiteral("light_mode"), 2, {}});
            const int brightMenu = addChild(0, MenuNode{0, labelRu(QStringLiteral("Яркость индикатора")), ready && m_snap.lightMode == 1, {}, {}, false, {}, 0, {}});
            for (int i = 1; i <= 5; ++i)
                addChild(brightMenu, MenuNode{0, QStringLiteral("%1/5").arg(i), true, {}, QStringLiteral("radio"), m_snap.lightBrightness == i, QStringLiteral("light_bright"), i, {}});
            const int speedMenu = addChild(0, MenuNode{0, labelRu(QStringLiteral("Скорость дыхания")), ready && m_snap.lightMode == 2, {}, {}, false, {}, 0, {}});
            for (int i = 1; i <= 5; ++i)
                addChild(speedMenu, MenuNode{0, QStringLiteral("%1/5").arg(i), true, {}, QStringLiteral("radio"), m_snap.lightSpeed == i, QStringLiteral("light_speed"), i, {}});
            addSeparator();
            addOpenQuit();
        }

        const QString nextIcon = selectIcon();
        const bool iconChanged = nextIcon != m_iconName;
        m_iconName = nextIcon;
        if (m_bus) {
            emitSignal(QStringLiteral("/StatusNotifierItem"), QStringLiteral("org.kde.StatusNotifierItem"), QStringLiteral("NewTitle"), {});
            if (iconChanged)
                emitSignal(QStringLiteral("/StatusNotifierItem"), QStringLiteral("org.kde.StatusNotifierItem"), QStringLiteral("NewIcon"), {});
            emitSignal(QStringLiteral("/StatusNotifierItem"), QStringLiteral("org.kde.StatusNotifierItem"), QStringLiteral("NewToolTip"), {});
            emitSignal(QStringLiteral("/StatusNotifierItem"), QStringLiteral("org.kde.StatusNotifierItem"), QStringLiteral("NewStatus"), {(m_connected || m_asleep || m_haveSnap) ? QStringLiteral("Active") : QStringLiteral("Passive")});
            emitSignal(QStringLiteral("/MenuBar"), QStringLiteral("com.canonical.dbusmenu"), QStringLiteral("LayoutUpdated"), {static_cast<uint>(0), -1});
        }
    }

    QString selectIcon() const
    {
        if (m_syncing)
            return QStringLiteral("ardor-delta-sync.svg");
        if (!m_connected && !m_asleep && m_lastErrorCode == QStringLiteral("no_access"))
            return QStringLiteral("ardor-delta-low.svg");
        if (!m_connected || m_asleep)
            return QStringLiteral("ardor-delta-sleep.svg");
        if (m_snap.batteryCharging || m_snap.deviceType == 2 || m_snap.deviceType == 3)
            return QStringLiteral("ardor-delta-chg.svg");
        const int pct = m_snap.batteryPercent;
        if (pct <= 15)
            return QStringLiteral("ardor-delta-low.svg");
        if (pct <= 35)
            return QStringLiteral("ardor-delta-bat1.svg");
        if (pct <= 69)
            return QStringLiteral("ardor-delta-bat2.svg");
        return QStringLiteral("ardor-delta-bat3.svg");
    }

    void setupIpcWatch()
    {
        const QString file = m_iconDir + QStringLiteral("/snapshot.json");
        QDir().mkpath(m_iconDir);
        // Watch the directory too: QSaveFile replaces the inode, and an
        // inotify watch on the old file alone can miss the next replacement.
        if (QFileInfo::exists(m_iconDir))
            m_watcher.addPath(m_iconDir);
        if (QFileInfo::exists(file))
            m_watcher.addPath(file);
        const auto touched = [this, file]() {
            if (!m_watcher.directories().contains(m_iconDir) && QFileInfo::exists(m_iconDir))
                m_watcher.addPath(m_iconDir);
            if (!m_watcher.files().contains(file) && QFileInfo::exists(file))
                m_watcher.addPath(file);
            m_ipcTimer.setSingleShot(true);
            m_ipcTimer.setInterval(80);
            m_ipcTimer.start();
        };
        QObject::connect(&m_watcher, &QFileSystemWatcher::fileChanged, this, [touched](const QString &) { touched(); });
        QObject::connect(&m_watcher, &QFileSystemWatcher::directoryChanged, this, [touched](const QString &) { touched(); });
        QObject::connect(&m_ipcTimer, &QTimer::timeout, this, [this]() { applyIpcSnapshot(); });
    }

    void applyIpcSnapshot()
    {
        QFile f(m_iconDir + QStringLiteral("/snapshot.json"));
        if (!f.open(QIODevice::ReadOnly))
            return;
        Snapshot snap;
        if (!snapshotFromJson(QJsonDocument::fromJson(f.readAll()).object(), snap))
            return;
        m_snap = snap;
        m_haveSnap = true;
        m_connected = true;
        m_asleep = false;
        m_lastErrorCode.clear();
        evaluateBattery();
        rebuild();
    }

    void setupUeventWatch()
    {
        m_netlinkFd = ::socket(AF_NETLINK, SOCK_DGRAM, NETLINK_KOBJECT_UEVENT);
        if (m_netlinkFd < 0)
            return;
        sockaddr_nl addr{};
        addr.nl_family = AF_NETLINK;
        addr.nl_pid = static_cast<unsigned>(getpid());
        addr.nl_groups = 1;
        if (::bind(m_netlinkFd, reinterpret_cast<sockaddr *>(&addr), sizeof(addr)) < 0) {
            ::close(m_netlinkFd);
            m_netlinkFd = -1;
            return;
        }
        m_netlinkNotifier = new QSocketNotifier(m_netlinkFd, QSocketNotifier::Read, this);
        QObject::connect(m_netlinkNotifier, &QSocketNotifier::activated, this, [this]() {
            bool relevant = false;
            bool added = false;
            char buf[8192];
            while (true) {
                const ssize_t n = ::recv(m_netlinkFd, buf, sizeof(buf), MSG_DONTWAIT);
                if (n <= 0)
                    break;
                const QByteArray text = QByteArray(buf, static_cast<int>(n)).toLower();
                if (text.contains("3554") || text.contains("hidraw")) {
                    relevant = true;
                    if (text.contains("action=add") || text.contains("action=bind"))
                        added = true;
                }
            }
            if (!relevant)
                return;
            if (added)
                m_ueventForceFull = true;
            m_ueventTimer.start(650);
        });
        m_ueventTimer.setSingleShot(true);
        QObject::connect(&m_ueventTimer, &QTimer::timeout, this, [this]() {
            const bool ff = m_ueventForceFull;
            m_ueventForceFull = false;
            poll(true, ff);
        });
    }

    void hoverPoll()
    {
        const qint64 now = m_clock.elapsed();
        if (now - m_lastPollMono < 2000)
            return;
        if (!m_connected || m_asleep || now - m_lastAwakeMono >= 15000)
            poll(false, false, true);
    }

    void emitSignal(const QString &path, const QString &iface, const QString &name, const QVariantList &args)
    {
        if (!m_bus)
            return;
        QDBusMessage sig = QDBusMessage::createSignal(path, iface, name);
        sig.setArguments(args);
        m_bus->send(sig);
    }

    void poll(bool manual, bool forceFull = false, bool showPulse = false)
    {
        if (m_busy)
            return;
        m_busy = true;
        m_lastPollMono = m_clock.elapsed();
        const bool pulse = manual || showPulse;
        if (pulse) {
            m_syncing = true;
            rebuild();
        }
        Snapshot snap;
        const QByteArray cachedEe = (!forceFull && m_haveSnap) ? m_snap.rawEeprom : QByteArray();
        const QString cachedFw = m_haveSnap ? m_snap.firmware : QStringLiteral("v2.18");
        const DeviceError e = readTraySnapshot(snap, cachedEe, cachedFw, forceFull, manual);
        m_busy = false;
        if (pulse)
            m_syncing = false;
        if (e.code == QStringLiteral("busy")) {
            rebuild();
            return;
        }
        if (e.ok()) {
            m_snap = snap;
            m_haveSnap = true;
            m_connected = true;
            m_asleep = false;
            m_lastErrorCode.clear();
            m_lastAwakeMono = m_clock.elapsed();
            writeTrayIpcSnapshot(m_snap);
            evaluateBattery();
        } else {
            m_connected = false;
            m_lastErrorCode = e.code;
            m_asleep = e.code == QStringLiteral("asleep");
            if (manual && e.code == QStringLiteral("asleep"))
                notify(labelRu(QStringLiteral("Мышь в режиме сна")), labelRu(QStringLiteral("Слегка сдвиньте мышь и повторите обновление.")), false);
            else if (!m_coldRetryDone && (e.code == QStringLiteral("asleep") || e.code == QStringLiteral("no_access"))) {
                m_coldRetryDone = true;
                QTimer::singleShot(12000, this, [this]() { poll(false, !m_haveSnap); });
            }
        }
        rebuild();
    }

    void evaluateBattery()
    {
        const int pct = m_snap.batteryPercent;
        const bool wired = (m_snap.usbPid == 0xF515 || m_snap.usbPid == 0xF5F6) || m_snap.deviceType == 2 || m_snap.deviceType == 3;
        if (m_snap.batteryCharging || wired || m_snap.batteryMv <= 3000 || pct <= 0) {
            if (m_snap.batteryCharging || wired)
                m_warned10 = m_warned20 = false;
            return;
        }
        if (pct >= 28)
            m_warned20 = false;
        if (pct >= 18)
            m_warned10 = false;
        if (pct <= 10 && !m_warned10) {
            m_warned10 = m_warned20 = true;
            notify(labelRu(QStringLiteral("Критический заряд мыши")) + QStringLiteral(" (%1%)").arg(pct),
                   labelRu(QStringLiteral("Напряжение "))
                       + QStringLiteral("%1 %2 (%3 %4). ").arg(m_snap.batteryMv).arg(labelRu(QStringLiteral("мВ")))
                             .arg(m_snap.reportRate).arg(labelRu(QStringLiteral("Гц")))
                       + labelRu(QStringLiteral("Подключите кабель USB-C.")), true);
        } else if (pct > 10 && pct <= 20 && !m_warned20) {
            m_warned20 = true;
            notify(labelRu(QStringLiteral("Низкий заряд мыши")) + QStringLiteral(" (%1%)").arg(pct),
                   labelRu(QStringLiteral("Осталось "))
                       + QStringLiteral("%1% (%2 %3, %4 %5).").arg(pct)
                             .arg(m_snap.batteryMv).arg(labelRu(QStringLiteral("мВ")))
                             .arg(m_snap.reportRate).arg(labelRu(QStringLiteral("Гц"))), false);
        }
    }

    void notify(const QString &summary, const QString &body, bool critical)
    {
        if (!m_bus)
            return;
        QDBusMessage call = QDBusMessage::createMethodCall(QStringLiteral("org.freedesktop.Notifications"), QStringLiteral("/org/freedesktop/Notifications"),
                                                           QStringLiteral("org.freedesktop.Notifications"), QStringLiteral("Notify"));
        QVariantMap hints;
        hints[QStringLiteral("urgency")] = QVariant::fromValue(static_cast<uchar>(critical ? 2 : 1));
        call << QStringLiteral("Ardor Delta") << static_cast<uint>(0) << QStringLiteral("ardor-delta") << summary << body << QStringList{}
             << hints << (critical ? 8000 : 5000);
        m_bus->asyncCall(call);
    }

    void openGui()
    {
        // The user service PATH may not include ~/.local/bin.
        QString exe = QStandardPaths::findExecutable(QStringLiteral("caelestia-ardor-delta"));
        if (exe.isEmpty())
            exe = QDir::homePath() + QStringLiteral("/.local/bin/caelestia-ardor-delta");
        if (QFileInfo::exists(exe))
            QProcess::startDetached(exe, {});
    }

    void perform(const QString &action, int value)
    {
        if (action == QStringLiteral("open_gui")) {
            openGui();
            return;
        }
        if (action == QStringLiteral("quit")) {
            QCoreApplication::quit();
            return;
        }
        if (action == QStringLiteral("refresh")) {
            poll(true);
            return;
        }
        if (m_busy)
            return;
        m_busy = true;
        m_syncing = true;
        rebuild();
        Snapshot fresh;
        const DeviceError readErr = readSnapshot(fresh);
        if (!readErr.ok()) {
            m_busy = false;
            m_syncing = false;
            m_connected = false;
            m_asleep = readErr.code == QStringLiteral("asleep");
            notify(labelRu(QStringLiteral("Не удалось применить настройку")), readErr.message, false);
            rebuild();
            return;
        }
        Config cfg = configFromSnapshot(fresh);
        if (action == QStringLiteral("stage")) {
            cfg.currentDpiStage = qBound(0, value, cfg.maxDpiStages - 1);
        } else if (action == QStringLiteral("rate")) {
            cfg.reportRate = value;
        } else if (action == QStringLiteral("perf")) {
            cfg.perfState = !cfg.perfState;
        } else if (action == QStringLiteral("turbo")) {
            cfg.turbo20k = !cfg.turbo20k;
        } else if (action == QStringLiteral("light_mode")) {
            cfg.lightMode = value;
        } else if (action == QStringLiteral("light_bright")) {
            cfg.lightBrightness = value;
        } else if (action == QStringLiteral("light_speed")) {
            cfg.lightSpeed = value;
        } else {
            m_busy = false;
            m_syncing = false;
            rebuild();
            return;
        }
        Snapshot out;
        int writes = 0;
        const DeviceError e = applyConfig(cfg, out, writes);
        m_busy = false;
        m_syncing = false;
        if (e.ok()) {
            m_snap = out;
            m_haveSnap = true;
            m_connected = true;
            m_asleep = false;
            writeTrayIpcSnapshot(m_snap);
            evaluateBattery();
        } else {
            m_connected = false;
            m_asleep = e.code == QStringLiteral("asleep");
            notify(labelRu(QStringLiteral("Не удалось применить настройку")), e.message, false);
        }
        rebuild();
    }};

} // namespace

int runTray(QCoreApplication &app, const QStringList &args)
{
    int interval = 300;
    for (int i = 0; i < args.size(); ++i) {
        if (args.at(i) == QStringLiteral("--interval") && i + 1 < args.size())
            interval = qMax(5, args.at(i + 1).toInt());
        else if (args.at(i).startsWith(QStringLiteral("--interval=")))
            interval = qMax(5, args.at(i).section(QLatin1Char('='), 1).toInt());
    }
    const QString lockDir = trayRuntimeDir();
    QDir().mkpath(lockDir);
    const QString lockPath = lockDir + QStringLiteral("/tray.lock");
    const int lockFd = ::open(lockPath.toLocal8Bit().constData(), O_CREAT | O_RDWR, 0600);
    if (lockFd < 0 || ::flock(lockFd, LOCK_EX | LOCK_NB) != 0) {
        fprintf(stderr, "caelestia-ardor-deltactl: агент трея уже запущен\n");
        if (lockFd >= 0)
            ::close(lockFd);
        return 1;
    }
    qDBusRegisterMetaType<TrayIconPixmap>();
    qDBusRegisterMetaType<TrayPixmapList>();
    qDBusRegisterMetaType<TrayToolTip>();
    qDBusRegisterMetaType<GroupProperty>();

    QDBusConnection bus = QDBusConnection::sessionBus();
    if (!bus.isConnected()) {
        fprintf(stderr, "caelestia-ardor-deltactl: нет сессионного D-Bus\n");
        return 1;
    }
    TrayAgent agent(&app, interval, englishLanguage());
    if (!bus.registerVirtualObject(QStringLiteral("/StatusNotifierItem"), &agent, QDBusConnection::SingleNode) ||
        !bus.registerVirtualObject(QStringLiteral("/MenuBar"), &agent, QDBusConnection::SingleNode)) {
        fprintf(stderr, "caelestia-ardor-deltactl: не удалось экспортировать трей в D-Bus\n");
        return 1;
    }
    agent.start(&bus);

    auto registerItem = [&bus]() {
        QDBusMessage call = QDBusMessage::createMethodCall(QStringLiteral("org.kde.StatusNotifierWatcher"), QStringLiteral("/StatusNotifierWatcher"),
                                                           QStringLiteral("org.kde.StatusNotifierWatcher"), QStringLiteral("RegisterStatusNotifierItem"));
        call << bus.baseService();
        bus.asyncCall(call);
    };
    registerItem();
    QDBusServiceWatcher watcher(QStringLiteral("org.kde.StatusNotifierWatcher"), bus, QDBusServiceWatcher::WatchForRegistration);
    QObject::connect(&watcher, &QDBusServiceWatcher::serviceRegistered, &app, [registerItem]() { registerItem(); });
    return app.exec();
}
