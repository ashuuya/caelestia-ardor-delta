// SPDX-License-Identifier: GPL-3.0-or-later
//
// Buttons and memory page: button assignments, device passport, EEPROM backups.

import QtQuick
import QtQuick.Layouts
import Caelestia.Config

PageScroll {
    id: root

    readonly property var draft: AppState.draft
    readonly property var status: AppState.status
    readonly property bool ready: AppState.live && root.draft.reportRate !== undefined

    readonly property var buttonNames: [
        "1. Левая кнопка (ЛКМ)",
        "2. Правая кнопка (ПКМ)",
        "3. Средняя кнопка (колесо)",
        "4. Боковая «Назад»",
        "5. Боковая «Вперёд»",
        "6. Нижняя кнопка DPI"
    ]

    readonly property var actionOptions: [
        { value: "01010053", text: "Левый клик (ЛКМ)" },
        { value: "01020052", text: "Правый клик (ПКМ)" },
        { value: "01040050", text: "Средний клик (СКМ)" },
        { value: "0108004c", text: "Боковая «Назад»" },
        { value: "01100044", text: "Боковая «Вперёд»" },
        { value: "05000050", text: "Цикл ступеней DPI" },
        { value: "00000055", text: "Отключена" }
    ]

    SectionHeader {
        first: true
        text: "Назначение кнопок"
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
            description: "Минимум одна кнопка должна оставаться назначенной на «Левый клик (ЛКМ)»"

            CsComboBox {
                options: root.actionOptions
                value: buttonRow.modelData
                placeholder: "Особое"
                onSelected: v => AppState.updateArray("buttons", buttonRow.index, v)
            }
        }
    }

    SectionHeader {
        text: "Паспорт устройства и резервные копии EEPROM"
    }

    SettingRow {
        first: true
        label: "Аппаратная платформа"
        description: "Ardor Delta (ARDW-DT3950-WT) · PixArt PAW3950 + Nordic nRF52840"
    }

    SettingRow {
        label: "Интерфейс и прошивка"
        description: root.ready ? `${root.status.connection} · ${root.status.firmware} · CID ${root.status.cid} · MID ${root.status.mid} · ${root.status.hidrawPath}` : "Нет данных"
    }

    SettingRow {
        label: "Состояние питания"
        description: root.ready ? `${root.status.batteryPercent}% · ${root.status.batteryMv} мВ · ${root.status.batteryCharging ? "заряжается" : "разрядка"}` : "Нет данных"
    }

    SettingRow {
        label: "Сохранить резервную копию EEPROM"
        description: "Записывает полный проверенный снимок 256 байт в ~/.local/state/compx-delta/"

        CsButton {
            text: "Сохранить дамп"
            icon: "save"
            tonal: true
            enabled: root.ready && !AppState.busy
            onClicked: AppState.backup()
        }
    }

    SettingRow {
        last: true
        label: "Восстановить заводской дамп"
        description: "Все параметры сенсора, DPI, частоты опроса и кнопок будут возвращены к эталонному заводскому дампу"

        CsButton {
            text: "Восстановить"
            icon: "restore"
            danger: true
            enabled: root.ready && !AppState.busy
            onClicked: AppState.restore()
        }
    }
}
