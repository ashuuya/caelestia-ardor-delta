// SPDX-License-Identifier: GPL-3.0-or-later
//
// CompX 8K (PAW3950 + nRF52840) protocol for Ardor Delta, ported from the
// read-only Python reference in docs/reference/ardor-delta.

#pragma once

#include <QByteArray>
#include <QJsonObject>
#include <QString>
#include <QStringList>
#include <QVector>

struct Snapshot {
    QString hidrawPath;
    int usbPid = 0;
    int cid = 0;
    int mid = 0;
    int deviceType = 0;
    QString firmware;
    int batteryPercent = 0;
    bool batteryCharging = false;
    int batteryMv = 0;
    int reportRate = 1000;
    int maxDpiStages = 1;
    int currentDpiStage = 0;
    QVector<int> dpiStages;
    QVector<int> dpiColors;
    int lodCode = 3;
    int debounceMs = 0;
    bool motionSync = true;
    bool angleSnap = false;
    bool ripple = false;
    int sleepCode = 6;
    int sensorMode = 1;
    bool perfState = false;
    int perfTimeCode = 30;
    bool turbo20k = false;
    int lightMode = 0;
    int lightBrightness = 5;
    int lightSpeed = 3;
    QVector<QByteArray> buttons;
    QByteArray rawEeprom;
};

struct Config {
    int reportRate = 1000;
    int maxDpiStages = 1;
    int currentDpiStage = 0;
    QVector<int> dpiStages;
    QVector<int> dpiColors;
    int lodCode = 3;
    int debounceMs = 0;
    bool motionSync = true;
    bool angleSnap = false;
    bool ripple = false;
    int sleepCode = 6;
    int sensorMode = 1;
    bool perfState = false;
    int perfTimeCode = 30;
    bool turbo20k = false;
    int lightMode = 0;
    int lightBrightness = 5;
    int lightSpeed = 3;
    QVector<QByteArray> buttons;
};

struct DeviceError {
    QString code;
    QString message;
    bool ok() const { return code.isEmpty(); }
};

QString stateDir();
QString factoryBackupPath();
QJsonObject snapshotToJson(const Snapshot &snap);
Config configFromSnapshot(const Snapshot &snap);
DeviceError configFromJson(const QJsonObject &obj, const Snapshot &base, Config &out);

DeviceError readSnapshot(Snapshot &out);
DeviceError readBatteryQuick(int &pct, bool &charging, int &mv, QString &connection);
DeviceError readTraySnapshot(Snapshot &out, const QByteArray &cachedEeprom, const QString &cachedFirmware,
                             bool forceFull, bool manual);
DeviceError applyConfig(const Config &target, Snapshot &out, int &writesCount);
DeviceError saveBackup(const QString &customPath, QString &outPath, Snapshot &snap);
DeviceError restoreBackup(const QString &path, Snapshot &out, int &writesCount);
void writeTrayIpcSnapshot(const Snapshot &snap);
bool snapshotFromJson(const QJsonObject &obj, Snapshot &out);
