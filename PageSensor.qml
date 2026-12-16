// SPDX-License-Identifier: GPL-3.0-or-later
//
// Sensor page: polling rate, lift-off distance, DPI stages and motion processing.

import QtQuick
pragma ComponentBehavior: Bound
import QtQuick.Layouts
import Caelestia.Config

PageScroll {
    id: root

    readonly property var draft: AppState.draft
    readonly property bool live: AppState.live
    readonly property bool ready: root.live && root.draft.reportRate !== undefined
    property int colorStage: -1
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
        { value: "3", text: "0.7 " + I18n.t("мм") },
        { value: "1", text: "1.0 " + I18n.t("мм") },
        { value: "2", text: "2.0 " + I18n.t("мм") }
    ]
    readonly property var stageOptions: [
        { value: "1", text: "1" }, { value: "2", text: "2" }, { value: "3", text: "3" },
        { value: "4", text: "4" }, { value: "5", text: "5" }, { value: "6", text: "6" }
    ]
    readonly property var dpiPresets: [400, 800, 1000, 1200, 1600, 2400, 3200, 6400]

    SettingsSection {
        SectionHeader {
            first: true
            text: I18n.t("Канал опроса и высота отрыва")
        }

        SettingRow {
            first: true
            label: I18n.t("Частота опроса (Polling Rate)")
            description: {
                if (!root.ready)
                    return I18n.t("Нет данных");
                const rate = root.draft.reportRate;
                const base = rate + I18n.t(" Гц") + I18n.t(" · интервал ") + (1000 / rate).toFixed(3) + I18n.t(" мс");
                return base + " · " + (rate <= 1000 ? I18n.t("оптимальная автономность") : I18n.t("режим Ultra (повышенный расход заряда)"));
            }

            CsSegmentedButtons {
                enabled: root.ready
                options: root.rateOptions
                value: root.ready ? String(root.draft.reportRate) : ""
                onSelected: v => AppState.update("reportRate", Number(v))
            }
        }

        SettingRow {
            last: true
            label: I18n.t("Высота отрыва (LOD)")
            description: I18n.t("Дистанция прекращения трекинга при подъёме мыши над ковром")

            CsSegmentedButtons {
                enabled: root.ready
                options: root.lodOptions
                value: root.ready ? String(root.draft.lodCode) : ""
                onSelected: v => AppState.update("lodCode", Number(v))
            }
        }

        SectionFooter { section: "sensor" }
    }

    SettingsSection {
        SectionHeader {
            first: true
            text: I18n.t("Ступени чувствительности (DPI)")
        }

        SettingRow {
            first: true
            label: I18n.t("Число ступеней")
            description: I18n.t("Диапазон PAW3950: 50–30000 DPI с точным шагом 50 DPI")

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

            delegate: DpiStageRow {
                id: stageRow

                required property int index
                stageIndex: index

                readonly property int stageCount: root.ready ? root.draft.maxDpiStages : 0
                dpi: (root.draft.dpiStages || [])[stageRow.index] || 1000
                colourValue: (root.draft.dpiColors || [])[stageRow.index] || 0xFFFFFF
                active: root.draft.currentDpiStage === stageRow.index
                first: false
                last: false
                onDpiCommitted: value => AppState.updateArray("dpiStages", stageRow.index, value)
                onActivateRequested: AppState.update("currentDpiStage", stageRow.index)
                onColorRequested: root.colorStage = stageRow.index
            }
        }

        SettingRow {
            last: true
            label: I18n.t("Пресеты DPI")
            description: I18n.t("Быстрая подстановка в активную ступень")

            Flow {
                id: presetFlow

                property bool fillWidth: true
                readonly property real naturalWidth: {
                    let w = 0;
                    let n = 0;
                    for (let i = 0; i < presetFlow.children.length; ++i) {
                        const c = presetFlow.children[i];
                        if (c && c.width > 0) {
                            w += c.width;
                            n++;
                        }
                    }
                    return w + Math.max(0, n - 1) * presetFlow.spacing;
                }
                spacing: Tokens.spacing.extraSmall
                width: naturalWidth
                height: implicitHeight

                Repeater {
                    model: root.dpiPresets

                    delegate: CsButton {
                        required property int modelData
                        text: String(modelData)
                        tonal: root.ready && (root.draft.dpiStages || [])[root.draft.currentDpiStage] === modelData
                        enabled: root.ready
                        onClicked: AppState.updateArray("dpiStages", root.draft.currentDpiStage, modelData)
                    }
                }
            }
        }

        SectionFooter { section: "dpi" }
    }

    SettingsSection {
        SectionHeader {
            first: true
            text: I18n.t("Обработка движения сенсора")
        }

        SettingRow {
            first: true
            label: "Motion Sync"
            description: I18n.t("Синхронизация выдачи кадров PAW3950 с тактами опроса")

            CsSwitch {
                enabled: root.ready
                checked: root.ready ? root.draft.motionSync === true : false
                onToggled: value => AppState.update("motionSync", value)
            }
        }

        SettingRow {
            label: I18n.t("Сглаживание углов (Angle Snapping)")
            description: I18n.t("Выпрямление близких к осевым горизонтальных и вертикальных движений")

            CsSwitch {
                enabled: root.ready
                checked: root.ready ? root.draft.angleSnap === true : false
                onToggled: value => AppState.update("angleSnap", value)
            }
        }

        SettingRow {
            last: true
            label: I18n.t("Подавление ряби (Ripple Control)")
            description: I18n.t("Фильтрация микрошума на экстремально высоких значениях DPI")

            CsSwitch {
                enabled: root.ready
                checked: root.ready ? root.draft.ripple === true : false
                onToggled: value => AppState.update("ripple", value)
            }
        }

        SectionFooter { section: "tracking" }

    }


    CsColorDialog {
        id: colorDialog
        open: root.colorStage >= 0
        colour: root.colorStage >= 0 ? ((root.draft.dpiColors || [])[root.colorStage] || 0xFFFFFF) : 0xFFFFFF
        onPicked: value => {
            if (root.colorStage >= 0)
                AppState.updateArray("dpiColors", root.colorStage, value);
            root.colorStage = -1;
        }
        onClosed: root.colorStage = -1
    }
}
