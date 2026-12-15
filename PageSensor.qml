// SPDX-License-Identifier: GPL-3.0-or-later
//
// Sensor page: polling rate, lift-off distance, DPI stages and motion processing.

import QtQuick
import QtQuick.Layouts
import Caelestia.Config

PageScroll {
    id: root

    readonly property var draft: AppState.draft
    readonly property bool live: AppState.live
    readonly property bool ready: root.live && root.draft.reportRate !== undefined

    readonly property var rateOptions: [
        { value: "125", text: "125" },
        { value: "250", text: "250" },
        { value: "500", text: "500" },
        { value: "1000", text: "1K" },
        { value: "2000", text: "2K" },
        { value: "4000", text: "4K" },
        { value: "8000", text: "8K" }
    ]

    readonly property var lodOptions: [
        { value: "3", text: "0.7 мм" },
        { value: "1", text: "1.0 мм" },
        { value: "2", text: "2.0 мм" }
    ]

    readonly property var stageOptions: [
        { value: "1", text: "1" },
        { value: "2", text: "2" },
        { value: "3", text: "3" },
        { value: "4", text: "4" },
        { value: "5", text: "5" },
        { value: "6", text: "6" }
    ]

    SectionHeader {
        first: true
        text: "Канал опроса и высота отрыва"
    }

    SettingRow {
        first: true
        label: "Частота опроса (Polling Rate)"
        description: root.ready ? `${root.draft.reportRate} Гц · интервал ${(1000 / root.draft.reportRate).toFixed(3)} мс` : "Нет данных"

        CsSegmentedButtons {
            enabled: root.ready
            options: root.rateOptions
            value: root.ready ? String(root.draft.reportRate) : ""
            onSelected: v => AppState.update("reportRate", Number(v))
        }
    }

    SettingRow {
        last: true
        label: "Высота отрыва (LOD)"
        description: "Дистанция прекращения трекинга при подъёме мыши над ковром"

        CsSegmentedButtons {
            enabled: root.ready
            options: root.lodOptions
            value: root.ready ? String(root.draft.lodCode) : ""
            onSelected: v => AppState.update("lodCode", Number(v))
        }
    }

    SectionHeader {
        text: "Ступени чувствительности (DPI)"
    }

    SettingRow {
        first: true
        label: "Число ступеней"
        description: "Диапазон PAW3950: 50–30000 DPI с точным шагом 50 DPI"

        CsSegmentedButtons {
            enabled: root.ready
            options: root.stageOptions
            value: root.ready ? String(root.draft.maxDpiStages) : ""
            onSelected: v => {
                const n = Number(v);
                const next = AppState.clone(AppState.draft);
                next.maxDpiStages = n;
                if (next.currentDpiStage >= n)
                    next.currentDpiStage = n - 1;
                AppState.draft = next;
            }
        }
    }

    Repeater {
        model: root.ready ? root.draft.maxDpiStages : 0

        delegate: SliderRow {
            id: stageRow

            required property int index

            readonly property bool active: root.draft.currentDpiStage === stageRow.index
            readonly property int dpi: (root.draft.dpiStages || [])[stageRow.index] || 1000

            first: stageRow.index === 0
            label: `Ступень ${stageRow.index + 1}${stageRow.active ? " · активна" : ""}`
            description: `Цвет индикатора #${((root.draft.dpiColors || [])[stageRow.index] || 0).toString(16).padStart(6, "0").toUpperCase()}`
            valueText: `${stageRow.dpi} DPI`
            stops: [50, 100, 200, 400, 800, 1600, 3200, 6400, 12800, 30000]
            value: stageRow.dpi
            integerStops: true
            onMoved: value => AppState.updateArray("dpiStages", stageRow.index, ((Math.round(value / 50) * 50)))
        }
    }

    SettingRow {
        label: "Активная ступень DPI"
        description: root.ready ? `Сейчас ${(root.draft.dpiStages || [])[root.draft.currentDpiStage] || 0} DPI` : "Нет данных"

        CsSegmentedButtons {
            enabled: root.ready
            options: root.ready ? Array.from({ length: root.draft.maxDpiStages }, (_, i) => ({ value: String(i), text: String(i + 1) })) : []
            value: root.ready ? String(root.draft.currentDpiStage) : ""
            onSelected: v => AppState.update("currentDpiStage", Number(v))
        }
    }

    SettingRow {
        label: "Пресеты DPI"
        description: "Быстрая подстановка в активную ступень"

        RowLayout {
            spacing: Tokens.spacing.extraSmall

            Repeater {
                model: [800, 1600, 3200, 6400]

                delegate: CsButton {
                    required property int modelData
                    text: String(modelData)
                    flat: true
                    enabled: root.ready
                    onClicked: AppState.updateArray("dpiStages", root.draft.currentDpiStage, modelData)
                }
            }
        }
    }

    SectionHeader {
        text: "Обработка движения сенсора"
    }

    SettingRow {
        first: true
        label: "Motion Sync"
        description: "Синхронизация выдачи кадров PAW3950 с тактами опроса"

        CsSwitch {
            enabled: root.ready
            checked: root.ready ? root.draft.motionSync === true : false
            onToggled: value => AppState.update("motionSync", value)
        }
    }

    SettingRow {
        label: "Сглаживание углов (Angle Snapping)"
        description: "Выпрямление близких к осевым горизонтальных и вертикальных движений"

        CsSwitch {
            enabled: root.ready
            checked: root.ready ? root.draft.angleSnap === true : false
            onToggled: value => AppState.update("angleSnap", value)
        }
    }

    SettingRow {
        last: true
        label: "Подавление ряби (Ripple Control)"
        description: "Фильтрация микрошума на экстремально высоких значениях DPI"

        CsSwitch {
            enabled: root.ready
            checked: root.ready ? root.draft.ripple === true : false
            onToggled: value => AppState.update("ripple", value)
        }
    }
}
