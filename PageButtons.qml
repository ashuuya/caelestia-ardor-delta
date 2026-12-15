// SPDX-License-Identifier: GPL-3.0-or-later
//
// Buttons and memory page: assignments, device passport, EEPROM backups and
// the interface language.

import QtQuick
import QtQuick.Layouts
import Caelestia.Config

PageScroll {
    id: root

    readonly property var draft: AppState.draft
    readonly property var status: AppState.status
    readonly property bool ready: AppState.live && root.draft.reportRate !== undefined
    property bool confirmRestore: false

    readonly property string leftClick: "01010053"
    readonly property var buttonNames: [
        "1. " + I18n.t("Левая кнопка (ЛКМ)"),
        "2. " + I18n.t("Правая кнопка (ПКМ)"),
        "3. " + I18n.t("Средняя кнопка (колесо)"),
        "4. " + I18n.t("Боковая «Назад»"),
        "5. " + I18n.t("Боковая «Вперёд»"),
        "6. " + I18n.t("Нижняя кнопка DPI")
    ]

    readonly property var actionOptions: [
        { value: "01010053", text: I18n.t("Левый клик (ЛКМ)") },
        { value: "01020052", text: I18n.t("Правый клик (ПКМ)") },
        { value: "01040050", text: I18n.t("Средний клик (СКМ)") },
        { value: "0108004c", text: I18n.t("Боковая «Назад»") },
        { value: "01100044", text: I18n.t("Боковая «Вперёд»") },
        { value: "05000050", text: I18n.t("Цикл ступеней DPI") },
        { value: "00000055", text: I18n.t("Отключена") }
    ]

    function optionsFor(value) {
        const options = root.actionOptions.slice();
        if (root.actionOptions.findIndex(o => o.value === value) === -1)
            options.push({ value: value, text: I18n.t("Особое (hex)") + " (" + String(value).toUpperCase() + ")" });
        return options;
    }

    function hasOtherLeft(index) {
        const buttons = root.draft.buttons || [];
        for (let i = 0; i < buttons.length; ++i) {
            if (i !== index && buttons[i] === root.leftClick)
                return true;
        }
        return false;
    }

    function assignButton(index, value) {
        const buttons = root.draft.buttons || [];
        if (buttons[index] === root.leftClick && value !== root.leftClick && !root.hasOtherLeft(index)) {
            AppState.toast(I18n.t("Хотя бы одна кнопка мыши обязана оставаться «Левым кликом (ЛКМ)»"), true);
            return;
        }
        AppState.updateArray("buttons", index, value);
    }

    SettingsSection {
        SectionHeader {
            first: true
            text: I18n.t("Назначение кнопок")
        }

        Repeater {
            model: root.ready ? root.draft.buttons || [] : []

            delegate: SettingRow {
                id: buttonRow

                required property int index
                required property string modelData

                first: buttonRow.index === 0
                last: buttonRow.index === 5
                label: root.buttonNames[buttonRow.index]
                description: I18n.t("Минимум одна кнопка должна оставаться назначенной на «Левый клик (ЛКМ)»")

                CsComboBox {
                    options: root.optionsFor(buttonRow.modelData)
                    value: buttonRow.modelData
                    placeholder: I18n.t("Особое")
                    onSelected: v => root.assignButton(buttonRow.index, v)
                }
            }
        }

        SectionFooter { section: "buttons" }
    }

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
            first: true
            text: I18n.t("Паспорт устройства и резервные копии EEPROM")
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
            label: I18n.t("Состояние питания")
            description: root.ready ? `${root.status.batteryPercent}% · ${root.status.batteryMv} ` + I18n.t("мВ · ") + I18n.t(root.status.batteryCharging ? "заряжается" : "разрядка") : I18n.t("Нет данных")
        }

        SettingRow {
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
        anchors.fill: parent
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
