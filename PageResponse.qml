// SPDX-License-Identifier: GPL-3.0-or-later
//
// Response page: click debounce, sensor mode, peak mode, sleep and DPI LED.
// Controls that the hardware ignores in the current mode are disabled, as in
// the original app.

import QtQuick
import QtQuick.Layouts
import Caelestia.Config

PageScroll {
    id: root

    readonly property var draft: AppState.draft
    readonly property bool ready: AppState.live && root.draft.reportRate !== undefined
    readonly property bool ultraForced: root.ready && (root.draft.reportRate >= 2000 || AppState.status.wired || root.draft.turbo20k)
    readonly property bool sensorEditable: root.ready && !root.ultraForced
    readonly property bool perfTimeEnabled: root.ready && root.draft.perfState === true
    readonly property bool lightSteady: root.ready && root.draft.lightMode === 1
    readonly property bool lightBreathing: root.ready && root.draft.lightMode === 2

    readonly property var sensorOptions: [
        { value: "1", text: "High / HP" },
        { value: "0", text: "Eco / LP" }
    ]
    readonly property var perfTimeOptions: [
        { value: "1", text: I18n.t("10с") }, { value: "3", text: I18n.t("30с") }, { value: "6", text: I18n.t("1м") },
        { value: "12", text: I18n.t("2м") }, { value: "30", text: I18n.t("5м") }, { value: "60", text: I18n.t("10м") },
        { value: "90", text: I18n.t("15м") }
    ]
    readonly property var sleepOptions: [
        { value: "1", text: I18n.t("10с") }, { value: "3", text: I18n.t("30с") }, { value: "6", text: I18n.t("1м") },
        { value: "12", text: I18n.t("2м") }, { value: "30", text: I18n.t("5м") }, { value: "60", text: I18n.t("10м") },
        { value: "90", text: I18n.t("15м") }, { value: "180", text: I18n.t("30м") }
    ]
    readonly property var lightOptions: [
        { value: "0", text: I18n.t("Выкл") },
        { value: "1", text: I18n.t("Постоянно") },
        { value: "2", text: I18n.t("Дыхание") }
    ]

    SettingsSection {
        SectionHeader {
            first: true
            text: I18n.t("Отклик клика и производительность PAW3950")
        }

        SliderRow {
            first: true
            label: I18n.t("Антидребезг клика (Debounce, мс)")
            description: I18n.t("0 мс — минимальная задержка для оптических переключателей")
            valueText: root.ready ? `${root.draft.debounceMs} ` + I18n.t("мс") : "—"
            stops: [0, 1, 2, 4, 8, 12, 16, 20]
            value: root.ready ? root.draft.debounceMs : 0
            showStops: true
            onMoved: value => AppState.update("debounceMs", Math.round(value))
        }

        SettingRow {
            label: I18n.t("Базовый режим сенсора (до 1000 Гц)")
            description: root.ultraForced
                ? I18n.t("Режим Ultra активен автоматически (≥ 2000 Гц / кабель / Turbo 20K)")
                : I18n.t("На частотах ≥ 2000 Гц и по кабелю автоматически активируется режим Ultra")

            CsSegmentedButtons {
                enabled: root.sensorEditable
                options: root.sensorOptions
                value: root.ready ? String(root.draft.sensorMode) : ""
                onSelected: v => AppState.update("sensorMode", Number(v))
            }
        }

        SettingRow {
            label: I18n.t("Киберспортивный пиковый режим (Highest Performance)")
            description: I18n.t("Удерживает максимальную частоту сканирования сенсора без провалов в простое")

            CsSwitch {
                enabled: root.ready
                checked: root.ready ? root.draft.perfState === true : false
                onToggled: value => AppState.update("perfState", value)
            }
        }

        SettingRow {
            label: I18n.t("Время удержания пикового режима")
            description: root.perfTimeEnabled ? I18n.t("Через сколько бездействия сбрасывать пиковое удержание") : I18n.t("Сначала включите пиковый режим")

            CsSegmentedButtons {
                enabled: root.perfTimeEnabled
                options: root.perfTimeOptions
                value: root.ready ? String(root.draft.perfTimeCode) : ""
                onSelected: v => AppState.update("perfTimeCode", Number(v))
            }
        }

        SettingRow {
            last: true
            label: I18n.t("Фиксация 20 000 FPS (Turbo Scan)")
            description: I18n.t("Принудительная частота сканирования 20K FPS (заметно ускоряет разряд батареи)")

            CsSwitch {
                enabled: root.ready
                checked: root.ready ? root.draft.turbo20k === true : false
                onToggled: value => AppState.update("turbo20k", value)
            }
        }

        SectionFooter { section: "response" }
    }

    SettingsSection {
        SectionHeader {
            first: true
            text: I18n.t("Энергосбережение")
        }

        SettingRow {
            first: true
            last: true
            label: I18n.t("Таймер перехода в глубокий сон")
            description: I18n.t("Время неподвижности до отключения радиоканала (пробуждение движением)")

            CsSegmentedButtons {
                enabled: root.ready
                options: root.sleepOptions
                value: root.ready ? String(root.draft.sleepCode) : ""
                onSelected: v => AppState.update("sleepCode", Number(v))
            }
        }

        SectionFooter { section: "power" }
    }

    SettingsSection {
        SectionHeader {
            first: true
            text: I18n.t("Световой индикатор ступени DPI")
        }

        SettingRow {
            first: true
            label: I18n.t("Режим индикатора")
            description: I18n.t("Отключение гасит светодиод, сохраняя выбранные цвета ступеней")

            CsSegmentedButtons {
                enabled: root.ready
                options: root.lightOptions
                value: root.ready ? String(root.draft.lightMode) : ""
                onSelected: v => AppState.update("lightMode", Number(v))
            }
        }

        SliderRow {
            label: I18n.t("Яркость свечения")
            description: root.lightSteady ? I18n.t("Действует в режиме «Постоянное свечение» (1–5)") : I18n.t("Доступно только в режиме «Постоянное свечение»")
            enabled: root.lightSteady
            valueText: root.ready ? `${root.draft.lightBrightness}/5` : "—"
            stops: [1, 2, 3, 4, 5]
            value: root.ready ? root.draft.lightBrightness : 1
            showStops: true
            onMoved: value => AppState.update("lightBrightness", Math.round(value))
        }

        SliderRow {
            last: true
            label: I18n.t("Скорость эффекта дыхания")
            description: root.lightBreathing ? I18n.t("Действует в режиме «Дыхание» (1–5)") : I18n.t("Доступно только в режиме «Дыхание»")
            enabled: root.lightBreathing
            valueText: root.ready ? `${root.draft.lightSpeed}/5` : "—"
            stops: [1, 2, 3, 4, 5]
            value: root.ready ? root.draft.lightSpeed : 1
            showStops: true
            onMoved: value => AppState.update("lightSpeed", Math.round(value))
        }

        SectionFooter { section: "led" }
    }

}
