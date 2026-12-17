// SPDX-License-Identifier: GPL-3.0-or-later
//
// Buttons page: button assignments with the mandatory left-click guard.

import QtQuick
pragma ComponentBehavior: Bound
import QtQuick.Layouts
import Caelestia.Config

PageScroll {
    id: root

    readonly property var draft: AppState.draft
    readonly property var status: AppState.status
    readonly property bool ready: AppState.live && root.draft.reportRate !== undefined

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

    function optionsFor(value, index) {
        const options = root.actionOptions.slice();
        const isKnown = v => options.findIndex(o => o.value === v) !== -1;
        if (!isKnown(value))
            options.push({ value: value, text: I18n.t("Особое (hex)") + " (" + String(value).toUpperCase() + ")" });
        const stored = (root.status.buttons || [])[index];
        if (stored && !isKnown(stored))
            options.push({ value: stored, text: I18n.t("Особое (hex)") + " (" + String(stored).toUpperCase() + ")" });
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
                    options: root.optionsFor(buttonRow.modelData, buttonRow.index)
                    value: buttonRow.modelData
                    placeholder: I18n.t("Особое")
                    onSelected: v => root.assignButton(buttonRow.index, v)
                }
            }
        }

        SectionFooter { section: "buttons" }
    }
}
