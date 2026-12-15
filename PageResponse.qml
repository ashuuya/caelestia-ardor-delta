// SPDX-License-Identifier: GPL-3.0-or-later
//
// Response page: click debounce, sensor mode, peak mode, sleep and DPI LED.

import QtQuick
import QtQuick.Layouts
import Caelestia.Config

PageScroll {
    id: root

    readonly property var draft: AppState.draft
    readonly property bool ready: AppState.live && root.draft.reportRate !== undefined

    readonly property var sensorOptions: [
        { value: "1", text: "High / HP" },
        { value: "0", text: "Eco / LP" }
    ]
    readonly property var perfTimeOptions: [
        { value: "1", text: "10с" },
        { value: "3", text: "30с" },
        { value: "6", text: "1м" },
        { value: "12", text: "2м" },
        { value: "30", text: "5м" },
        { value: "60", text: "10м" },
        { value: "90", text: "15м" }
    ]
    readonly property var sleepOptions: [
        { value: "1", text: "10с" },
        { value: "3", text: "30с" },
        { value: "6", text: "1м" },
        { value: "12", text: "2м" },
        { value: "30", text: "5м" },
        { value: "60", text: "10м" },
        { value: "90", text: "15м" },
        { value: "180", text: "30м" }
    ]
    readonly property var lightOptions: [
        { value: "0", text: "Выкл" },
        { value: "1", text: "Постоянно" },
        { value: "2", text: "Дыхание" }
    ]

    SectionHeader {
        first: true
        text: "Отклик клика и производительность PAW3950"
    }

    SliderRow {
        first: true
        label: "Антидребезг клика (Debounce, мс)"
        description: "0 мс — минимальная задержка для оптических переключателей"
        valueText: root.ready ? `${root.draft.debounceMs} мс` : "—"
        stops: [0, 1, 2, 4, 8, 12, 16, 20]
        value: root.ready ? root.draft.debounceMs : 0
        showStops: true
        onMoved: value => AppState.update("debounceMs", Math.round(value))
    }

    SettingRow {
        label: "Базовый режим сенсора (до 1000 Гц)"
        description: "На частотах ≥ 2000 Гц и по кабелю автоматически активируется режим Ultra"

        CsSegmentedButtons {
            enabled: root.ready
            options: root.sensorOptions
            value: root.ready ? String(root.draft.sensorMode) : ""
            onSelected: v => AppState.update("sensorMode", Number(v))
        }
    }

    SettingRow {
        label: "Киберспортивный пиковый режим (Highest Performance)"
        description: "Удерживает максимальную частоту сканирования сенсора без провалов в простое"

        CsSwitch {
            enabled: root.ready
            checked: root.ready ? root.draft.perfState === true : false
            onToggled: value => AppState.update("perfState", value)
        }
    }

    SettingRow {
        label: "Время удержания пикового режима"
        description: "Через сколько бездействия сбрасывать пиковое удержание"

        CsSegmentedButtons {
            enabled: root.ready
            options: root.perfTimeOptions
            value: root.ready ? String(root.draft.perfTimeCode) : ""
            onSelected: v => AppState.update("perfTimeCode", Number(v))
        }
    }

    SettingRow {
        last: true
        label: "Фиксация 20 000 FPS (Turbo Scan)"
        description: "Принудительная частота сканирования 20K FPS (заметно ускоряет разряд батареи)"

        CsSwitch {
            enabled: root.ready
            checked: root.ready ? root.draft.turbo20k === true : false
            onToggled: value => AppState.update("turbo20k", value)
        }
    }

    SectionHeader {
        text: "Энергосбережение"
    }

    SettingRow {
        first: true
        last: true
        label: "Таймер перехода в глубокий сон"
        description: "Время неподвижности до отключения радиоканала (пробуждение движением)"

        CsSegmentedButtons {
            enabled: root.ready
            options: root.sleepOptions
            value: root.ready ? String(root.draft.sleepCode) : ""
            onSelected: v => AppState.update("sleepCode", Number(v))
        }
    }

    SectionHeader {
        text: "Световой индикатор ступени DPI"
    }

    SettingRow {
        first: true
        label: "Режим индикатора"
        description: "Отключение гасит светодиод, сохраняя выбранные цвета ступеней"

        CsSegmentedButtons {
            enabled: root.ready
            options: root.lightOptions
            value: root.ready ? String(root.draft.lightMode) : ""
            onSelected: v => AppState.update("lightMode", Number(v))
        }
    }

    SliderRow {
        label: "Яркость свечения"
        description: "Действует в режиме «Постоянное свечение» (1–5)"
        valueText: root.ready ? `${root.draft.lightBrightness}/5` : "—"
        stops: [1, 2, 3, 4, 5]
        value: root.ready ? root.draft.lightBrightness : 1
        showStops: true
        onMoved: value => AppState.update("lightBrightness", Math.round(value))
    }

    SliderRow {
        last: true
        label: "Скорость эффекта дыхания"
        description: "Действует в режиме «Дыхание» (1–5)"
        valueText: root.ready ? `${root.draft.lightSpeed}/5` : "—"
        stops: [1, 2, 3, 4, 5]
        value: root.ready ? root.draft.lightSpeed : 1
        showStops: true
        onMoved: value => AppState.update("lightSpeed", Math.round(value))
    }
}
