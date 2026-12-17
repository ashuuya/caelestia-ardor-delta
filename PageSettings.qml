// SPDX-License-Identifier: GPL-3.0-or-later
//
// Settings page: device passport, application info, language and EEPROM
// backups, laid out like Caelestia Nexus settings.

import QtQuick
import QtQuick.Layouts
import Quickshell
import Caelestia.Config

PageScroll {
    id: root

    readonly property var status: AppState.status
    readonly property bool ready: AppState.live && root.status.reportRate !== undefined
    property bool confirmRestore: false

    readonly property string configPath: {
        const base = Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config");
        return base + "/ardor-delta/settings.json";
    }
    readonly property string factoryDumpPath: (Quickshell.env("HOME") || "") + "/.local/state/compx-delta/eeprom-factory-20261023.bin"

    function sleepLabel(code) {
        const map = {
            1: "10с", 3: "30с", 6: "1м", 12: "2м", 30: "5м",
            60: "10м", 90: "15м", 180: "30м"
        };
        return map[code] ? I18n.t(map[code]) : String(code);
    }

    SettingsSection {
        SectionHeader {
            first: true
            text: I18n.t("Резервные копии EEPROM")
        }

        SettingRow {
            first: true
            label: I18n.t("Сохранить резервную копию EEPROM")
            description: I18n.t("Записывает полный проверенный снимок 256 байт в ~/.local/state/compx-delta/")

            CsButton {
                text: I18n.t("Сохранить дамп")
                icon: "save"
                tonal: true
                enabled: root.ready && !AppState.busy
                onClicked: AppState.backup()
            }
        }

        SettingRow {
            last: true
            label: I18n.t("Восстановить заводской дамп")
            description: I18n.t("Все параметры сенсора, DPI, частоты опроса и кнопок будут возвращены к эталонному заводскому дампу")

            CsButton {
                text: I18n.t("Восстановить")
                icon: "restore"
                danger: true
                enabled: root.ready && !AppState.busy && root.status.factoryAvailable !== false
                onClicked: root.confirmRestore = true
            }
        }
    }

    SettingsSection {
        SectionHeader {
            first: true
            text: I18n.t("Устройство")
        }

        SettingGroup {
        SettingRow {
            divided: true
            first: true
            label: I18n.t("Аппаратная платформа")

            Text {
                text: "Ardor Delta (ARDW-DT3950-WT) · PixArt PAW3950 + Nordic nRF52840"
                color: Colours.colours.onSurfaceVariant
                font: Tokens.font.body.small
            }
        }

        SettingRow {
            divided: true
            label: I18n.t("Прошивка")

            Text {
                text: root.ready ? root.status.firmware : "—"
                color: Colours.colours.onSurfaceVariant
                font: Tokens.font.body.small
            }
        }

        SettingRow {
            divided: true
            label: I18n.t("Связь и узел")

            Text {
                text: root.ready ? `${I18n.t(root.status.connection)} · ${root.status.hidrawPath}` : "—"
                color: Colours.colours.onSurfaceVariant
                font: Tokens.font.body.small
            }
        }

        SettingRow {
            divided: true
            label: I18n.t("Идентификаторы")

            Text {
                text: root.ready ? `3554:${root.status.usbPid.toString(16).padStart(4, "0")} · CID ${root.status.cid} · MID ${root.status.mid}` : "—"
                color: Colours.colours.onSurfaceVariant
                font: Tokens.font.body.small
            }
        }

        SettingRow {
            divided: true
            last: true
            label: I18n.t("Питание и сон")

            Text {
                text: root.ready ? `${root.status.batteryPercent}% · ${root.status.batteryMv} ${I18n.t("мВ")} · ${I18n.t(root.status.batteryCharging ? "заряжается" : "разрядка")} · ${root.sleepLabel(root.status.sleepCode)} · ${root.status.reportRate} ${I18n.t("Гц")}` : "—"
                color: Colours.colours.onSurfaceVariant
                font: Tokens.font.body.small
            }
        }
        }
    }

    SettingsSection {
        SectionHeader {
            first: true
            text: I18n.t("Приложение")
        }

        SettingGroup {
        SettingRow {
            divided: true
            first: true
            label: I18n.t("Язык интерфейса")
            description: I18n.t("Применяется сразу, без перезапуска.")

            CsSegmentedButtons {
                options: [
                    { value: "ru", text: I18n.t("Русский") },
                    { value: "en", text: "English" }
                ]
                value: I18n.language
                onSelected: v => {
                    I18n.setLanguage(v);
                    AppState.toast(I18n.t("Язык интерфейса изменён"));
                }
            }
        }

        SettingRow {
            divided: true
            label: I18n.t("Демон")
            description: I18n.t("Один процесс владеет устройством и питает окно.")

            RowLayout {
                spacing: Tokens.spacing.small

                Rectangle {
                    Layout.alignment: Qt.AlignVCenter
                    implicitWidth: Tokens.padding.extraSmall
                    implicitHeight: implicitWidth
                    radius: Tokens.rounding.full
                    color: AppState.connected ? Colours.colours.primary : Colours.colours.error
                }

                Text {
                    Layout.alignment: Qt.AlignVCenter
                    text: AppState.connected ? I18n.t("Подключён") : I18n.t("Нет связи")
                    color: Colours.colours.onSurface
                    font: Tokens.font.body.small
                }
            }
        }

        SettingRow {
            divided: true
            label: I18n.t("Версия")

            Text {
                text: I18n.appVersion || "—"
                color: Colours.colours.onSurfaceVariant
                font: Tokens.font.body.small
            }
        }

        SettingRow {
            divided: true
            label: I18n.t("Сокет")

            Text {
                text: DaemonClient.socketPath
                color: Colours.colours.onSurfaceVariant
                font: Tokens.font.body.small
            }
        }

        SettingRow {
            divided: true
            last: true
            label: I18n.t("Файл настроек")

            Text {
                text: root.configPath
                color: Colours.colours.onSurfaceVariant
                font: Tokens.font.body.small
            }
        }
        }
    }

    Rectangle {
        Layout.fillWidth: true
        Layout.topMargin: Tokens.spacing.medium
        implicitHeight: note.implicitHeight + Tokens.padding.large * 2
        radius: Tokens.rounding.large
        color: Colours.layer(Colours.colours.surfaceContainerHigh, 1)

        Text {
            id: note

            anchors.fill: parent
            anchors.margins: Tokens.padding.large
            text: I18n.t("Нативный конфигуратор для Ardor Delta. Демон и окно разделены: закройте окно — мышь продолжит работать.")
            color: Colours.colours.onSurfaceVariant
            font: Tokens.font.body.small
            wrapMode: Text.Wrap
        }
    }

    CsDialog {
        id: restoreDialog

        open: root.confirmRestore
        title: I18n.t("Восстановить заводские настройки?")
        onClosed: root.confirmRestore = false

        Text {
            width: parent.width
            text: I18n.t("Все параметры сенсора, DPI, частоты опроса и кнопок будут возвращены к эталонному заводскому дампу. Текущие настройки мыши будут перезаписаны.")
            color: Colours.colours.onSurfaceVariant
            font: Tokens.font.body.medium
            wrapMode: Text.Wrap
        }

        Text {
            width: parent.width
            text: I18n.t("Файл: ") + root.factoryDumpPath
            color: Colours.colours.outline
            font: Tokens.font.label.small
            wrapMode: Text.Wrap
        }

        RowLayout {
            width: parent.width
            spacing: Tokens.spacing.small

            Item {
                Layout.fillWidth: true
            }

            CsButton {
                text: I18n.t("Отмена")
                onClicked: root.confirmRestore = false
            }

            CsButton {
                text: I18n.t("Восстановить")
                icon: "restore"
                danger: true
                onClicked: {
                    root.confirmRestore = false;
                    AppState.restore();
                }
            }
        }
    }
}
