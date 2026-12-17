// SPDX-License-Identifier: GPL-3.0-or-later
//
// One DPI stage row: active selector, colour swatch, exact value field and
// logarithmic slider. Sizes and corners follow Caelestia Nexus SliderRow.

import QtQuick
import QtQuick.Layouts
import Caelestia.Config

Rectangle {
    id: root

    property int stageIndex: 0
    property int dpi: 1000
    property int colourValue: 0xFFFFFF
    property bool active: false
    property bool first: false
    property bool last: false
    signal dpiCommitted(int value)
    signal colorRequested()
    signal activateRequested()
    signal edited()

    readonly property int minDpi: 50
    readonly property int maxDpi: 30000

    // Exponential step: 50 DPI near the bottom, growing smoothly to 1000 DPI
    // near 30000 so everyday values below 6400 stay easy to hit. Always a
    // multiple of 50, the firmware's native granularity.
    function rawStep(v) {
        const t = Math.max(0, Math.min(1, v / 30000));
        return 50 * Math.pow(1000 / 50, t);
    }
    function stepFor(v) {
        return Math.max(50, Math.round(root.rawStep(v) / 50) * 50);
    }
    function snapDpi(v) {
        const c = Math.max(root.minDpi, Math.min(root.maxDpi, v));
        if (c >= root.maxDpi)
            return root.maxDpi;
        const step = root.stepFor(c);
        return Math.max(root.minDpi, Math.min(root.maxDpi, Math.round(c / step) * step));
    }
    function stepDpi(v, direction) {
        const step = root.stepFor(v);
        const next = v + direction * step;
        return Math.max(root.minDpi, Math.min(root.maxDpi, Math.round(next / 50) * 50));
    }

    function commitText(text) {
        const n = Number(String(text).replace(/[^0-9]/g, ""));
        if (!isFinite(n) || n <= 0)
            return;
        root.dpiCommitted(root.snapDpi(Math.round(n / 50) * 50));
    }

    Layout.fillWidth: true
    implicitWidth: Tokens.font.body.medium.pointSize * 24
    implicitHeight: layout.implicitHeight + Tokens.padding.large + Tokens.padding.medium
    color: Colours.layer(Colours.colours.surfaceContainer, 1)
    topLeftRadius: root.first ? Tokens.rounding.extraLarge : Tokens.rounding.extraSmall
    topRightRadius: root.topLeftRadius
    bottomLeftRadius: root.last ? Tokens.rounding.extraLarge : Tokens.rounding.extraSmall
    bottomRightRadius: root.bottomLeftRadius

    ColumnLayout {
        id: layout

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.leftMargin: Tokens.padding.largeIncreased
        anchors.rightMargin: Tokens.padding.largeIncreased
        anchors.topMargin: Tokens.padding.large
        spacing: Tokens.spacing.medium

        RowLayout {
            Layout.fillWidth: true
            spacing: Tokens.spacing.medium

            Text {
                Layout.fillWidth: true
                text: I18n.t("Ступень ") + (root.stageIndex + 1)
                color: Colours.colours.onSurface
                font: Tokens.font.body.small
                elide: Text.ElideRight
            }

            CsButton {
                text: root.active ? I18n.t("● Активна") : I18n.t("Выбрать")
                tonal: !root.active
                primary: root.active
                onClicked: root.activateRequested()
            }

            Rectangle {
                id: colorSwatch

                implicitWidth: Tokens.font.body.medium.pointSize * 2
                implicitHeight: implicitWidth
                radius: Tokens.rounding.full
                color: "#" + root.colourValue.toString(16).padStart(6, "0")
                border.width: colorSwatch.activeFocus ? 2 : 1
                border.color: colorSwatch.activeFocus ? Colours.colours.primary : Colours.colours.outline
                activeFocusOnTab: true
                Accessible.role: Accessible.Button
                Accessible.name: I18n.t("Цвет индикатора ступени DPI")
                Accessible.onPressAction: root.colorRequested()
                Keys.onPressed: event => {
                    if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
                        root.colorRequested();
                        event.accepted = true;
                    }
                }

                CsStateLayer {
                    anchors.fill: parent
                    radius: parent.radius
                    onClicked: root.colorRequested()
                }
            }

            RowLayout {
                spacing: Tokens.spacing.extraSmall / 2

                Item {
                    id: minusButton

                    activeFocusOnTab: true
                    Accessible.role: Accessible.Button
                    Accessible.name: I18n.t("Уменьшить DPI")
                    Accessible.onPressAction: if (root.dpi > 50) root.dpiCommitted(root.stepDpi(root.dpi, -1))
                    Keys.onPressed: event => {
                        if (root.dpi > 50 && (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space)) {
                            root.dpiCommitted(root.stepDpi(root.dpi, -1));
                            event.accepted = true;
                        }
                    }

                    readonly property int buttonHeight: {
                        const h = minusIcon.implicitHeight + Tokens.padding.extraSmall * 2;
                        return h % 2 !== 0 ? h + 1 : h;
                    }
                    implicitWidth: buttonHeight
                    implicitHeight: buttonHeight
                    opacity: root.dpi > 50 ? 1 : 0.38

                    Rectangle {
                        anchors.fill: parent
                        radius: Tokens.rounding.full
                        topRightRadius: minusLayer.pressed ? Tokens.rounding.small : Tokens.rounding.extraSmall
                        bottomRightRadius: minusLayer.pressed ? Tokens.rounding.small : Tokens.rounding.extraSmall
                        color: Colours.layer(Colours.colours.surfaceContainerHighest, 2)

                        Behavior on topRightRadius {
                            NumberAnimation {
                                duration: Tokens.anim.durations.expressiveDefaultEffects
                                easing: Tokens.anim.expressiveDefaultEffects
                            }
                        }
                        Behavior on bottomRightRadius {
                            NumberAnimation {
                                duration: Tokens.anim.durations.expressiveDefaultEffects
                                easing: Tokens.anim.expressiveDefaultEffects
                            }
                        }
                    }

                    CsIcon {
                        id: minusIcon

                        anchors.centerIn: parent
                        anchors.horizontalCenterOffset: minusLayer.pressed ? 0 : 2
                        text: "remove"
                        fill: 1
                        color: Colours.colours.onSurface

                        Behavior on anchors.horizontalCenterOffset {
                            NumberAnimation {
                                duration: Tokens.anim.durations.expressiveDefaultEffects
                                easing: Tokens.anim.expressiveDefaultEffects
                            }
                        }
                    }

                    CsStateLayer {
                        id: minusLayer

                        anchors.fill: parent
                        radius: Tokens.rounding.full
                        topRightRadius: Tokens.rounding.extraSmall
                        bottomRightRadius: Tokens.rounding.extraSmall
                        enabled: root.dpi > 50
                        color: Colours.colours.onSurface
                    }

                    Timer {
                        id: minusRepeat

                        readonly property int repeatRate: 400
                        readonly property int repeatDecay: 50
                        running: minusLayer.pressed && root.dpi > 50
                        interval: repeatRate
                        repeat: true
                        triggeredOnStart: true
                        onRunningChanged: if (!running) interval = repeatRate
                        onTriggered: {
                            root.dpiCommitted(root.stepDpi(root.dpi, -1));
                            if (interval > repeatDecay)
                                interval -= repeatDecay;
                        }
                    }

                    Rectangle {
                        anchors.fill: parent
                        radius: Tokens.rounding.full
                        color: "transparent"
                        border.width: minusButton.activeFocus ? 2 : 0
                        border.color: Colours.colours.primary
                        z: 10
                    }
                }

                TextMetrics {
                    id: valueMetrics

                    font: Tokens.font.body.small
                    text: "30000"
                }

                Rectangle {
                    id: valueBox

                    implicitWidth: Math.max(65, Math.ceil(valueMetrics.advanceWidth) + Tokens.padding.medium * 2 + Tokens.padding.extraSmall)
                    implicitHeight: plusButton.implicitHeight
                    radius: Tokens.rounding.extraSmall
                    color: Colours.layer(Colours.colours.surfaceContainerHighest, 2)
                    border.width: valueInput.activeFocus ? 2 : 0
                    border.color: Colours.colours.primary

                    TextInput {
                        id: valueInput

                        activeFocusOnTab: true
                        Accessible.role: Accessible.EditableText
                        Accessible.name: "DPI"
                        Accessible.onPressAction: valueInput.forceActiveFocus()
                        anchors.fill: parent
                        anchors.leftMargin: Tokens.padding.medium
                        anchors.rightMargin: Tokens.padding.medium
                        horizontalAlignment: TextInput.AlignHCenter
                        verticalAlignment: TextInput.AlignVCenter
                        color: Colours.colours.onSurface
                        selectionColor: Colours.colours.primary
                        selectedTextColor: Colours.colours.onPrimary
                        font: Tokens.font.body.small
                        renderType: Text.NativeRendering
                        inputMethodHints: Qt.ImhFormattedNumbersOnly
                        validator: IntValidator { bottom: 0; top: 30000 }
                        selectByMouse: true
                        clip: true
                        onEditingFinished: root.commitText(text)
                        onAccepted: {
                            root.commitText(text);
                            Qt.callLater(() => valueInput.text = String(root.dpi));
                        }
                    }

                    Binding {
                        target: valueInput
                        property: "text"
                        value: String(root.dpi)
                        when: !valueInput.activeFocus
                    }
                }

                Item {
                    id: plusButton

                    activeFocusOnTab: true
                    Accessible.role: Accessible.Button
                    Accessible.name: I18n.t("Увеличить DPI")
                    Accessible.onPressAction: if (root.dpi < 30000) root.dpiCommitted(root.stepDpi(root.dpi, 1))
                    Keys.onPressed: event => {
                        if (root.dpi < 30000 && (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space)) {
                            root.dpiCommitted(root.stepDpi(root.dpi, 1));
                            event.accepted = true;
                        }
                    }

                    readonly property int buttonHeight: {
                        const h = plusIcon.implicitHeight + Tokens.padding.extraSmall * 2;
                        return h % 2 !== 0 ? h + 1 : h;
                    }
                    implicitWidth: buttonHeight
                    implicitHeight: buttonHeight
                    opacity: root.dpi < 30000 ? 1 : 0.38

                    Rectangle {
                        anchors.fill: parent
                        radius: Tokens.rounding.full
                        topLeftRadius: plusLayer.pressed ? Tokens.rounding.small : Tokens.rounding.extraSmall
                        bottomLeftRadius: plusLayer.pressed ? Tokens.rounding.small : Tokens.rounding.extraSmall
                        color: Colours.layer(Colours.colours.surfaceContainerHighest, 2)

                        Behavior on topLeftRadius {
                            NumberAnimation {
                                duration: Tokens.anim.durations.expressiveDefaultEffects
                                easing: Tokens.anim.expressiveDefaultEffects
                            }
                        }
                        Behavior on bottomLeftRadius {
                            NumberAnimation {
                                duration: Tokens.anim.durations.expressiveDefaultEffects
                                easing: Tokens.anim.expressiveDefaultEffects
                            }
                        }
                    }

                    CsIcon {
                        id: plusIcon

                        anchors.centerIn: parent
                        anchors.horizontalCenterOffset: plusLayer.pressed ? 0 : -2
                        text: "add"
                        fill: 1
                        color: Colours.colours.onSurface

                        Behavior on anchors.horizontalCenterOffset {
                            NumberAnimation {
                                duration: Tokens.anim.durations.expressiveDefaultEffects
                                easing: Tokens.anim.expressiveDefaultEffects
                            }
                        }
                    }

                    CsStateLayer {
                        id: plusLayer

                        anchors.fill: parent
                        radius: Tokens.rounding.full
                        topLeftRadius: Tokens.rounding.extraSmall
                        bottomLeftRadius: Tokens.rounding.extraSmall
                        enabled: root.dpi < 30000
                        color: Colours.colours.onSurface
                    }

                    Timer {
                        id: plusRepeat

                        readonly property int repeatRate: 400
                        readonly property int repeatDecay: 50
                        running: plusLayer.pressed && root.dpi < 30000
                        interval: repeatRate
                        repeat: true
                        triggeredOnStart: true
                        onRunningChanged: if (!running) interval = repeatRate
                        onTriggered: {
                            root.dpiCommitted(root.stepDpi(root.dpi, 1));
                            if (interval > repeatDecay)
                                interval -= repeatDecay;
                        }
                    }

                    Rectangle {
                        anchors.fill: parent
                        radius: Tokens.rounding.full
                        color: "transparent"
                        border.width: plusButton.activeFocus ? 2 : 0
                        border.color: Colours.colours.primary
                        z: 10
                    }
                }
            }
        }

        CsSlider {
            Layout.fillWidth: true
            stops: [50, 100, 200, 400, 800, 1600, 3200, 6400, 12800, 30000]
            integerStops: true
            snapFunction: value => root.snapDpi(value)
            value: root.dpi
            onMoved: value => root.dpiCommitted(root.snapDpi(Math.round(value / 50) * 50))
        }
    }
}
