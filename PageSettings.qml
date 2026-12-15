// SPDX-License-Identifier: GPL-3.0-or-later
//
// Settings page: interface language, device passport and EEPROM backups.

import QtQuick
import QtQuick.Layouts
import Caelestia.Config

PageScroll {
    id: root

    readonly property var status: AppState.status
    readonly property bool ready: AppState.live && root.status.reportRate !== undefined
    property bool confirmRestore: false

    SettingsSection {
        SectionHeader {
            first: true
            text: I18n.t("Интерфейс")
        }

        SettingRow {
            first: true
            last: true
            label: I18n.t("Язык интерфейса")
            description: I18n.t("Применяется сразу: окно и меню трея перестраиваются без перезапуска")

            CsSegmentedButtons {
                options: [
                    { value: "ru", text: I18n.t("Русский", true) },
                    { value: "en", text: "English" }
                ]
                value: I18n.language
                onSelected: v => {
                    if (v !== I18n.language) {
                        I18n.setLanguage(v);
                        AppState.toast(I18n.t("Язык интерфейса изменён"));
                    }
                }
            }
        }
    }

    SettingsSection {
        SectionHeader {
            text: I18n.t("Паспорт устройства")
        }

        SettingRow {
            first: true
            label: I18n.t("Аппаратная платформа")
            description: "Ardor Delta (ARDW-DT3950-WT) · PixArt PAW3950 + Nordic nRF52840"
        }

        SettingRow {
            label: I18n.t("Интерфейс и прошивка")
            description: root.ready ? `${root.status.connection} · ${root.status.firmware} · CID ${root.status.cid} · MID ${root.status.mid} · ${root.status.hidrawPath}` : I18n.t("Нет данных")
        }

        SettingRow {
            last: true
            label: I18n.t("Состояние питания")
            description: root.ready ? `${root.status.batteryPercent}% · ${root.status.batteryMv} ` + I18n.t("мВ · ") + I18n.t(root.status.batteryCharging ? "заряжается" : "разрядка") : I18n.t("Нет данных")
        }
    }

    SettingsSection {
        SectionHeader {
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
                enabled: root.ready && !AppState.busy
                onClicked: {
                    if (root.status.factoryAvailable === false)
                        AppState.toast(I18n.t("Заводской дамп не найден: ") + "eeprom-factory-20261023.bin", true);
                    else
                        root.confirmRestore = true;
                }
            }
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

        RowLayout {
            width: parent.width
            spacing: Tokens.spacing.small

            Item { Layout.fillWidth: true }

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
