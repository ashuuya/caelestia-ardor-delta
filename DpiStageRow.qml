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

    function commitText(text) {
        const n = Number(String(text).replace(/[^0-9]/g, ""));
        if (!isFinite(n) || n <= 0)
            return;
        root.dpiCommitted(Math.max(50, Math.min(30000, Math.round(n / 50) * 50)));
    }

    Layout.fillWidth: true
    implicitWidth: Tokens.font.body.medium.pointSize * 24
    implicitHeight: layout.implicitHeight + Tokens.padding.large + Tokens.padding.medium
    color: Colours.layer(Colours.colours.surfaceContainerHigh, 1)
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
                implicitWidth: Tokens.font.body.medium.pointSize * 2
                implicitHeight: implicitWidth
                radius: Tokens.rounding.full
                color: "#" + root.colourValue.toString(16).padStart(6, "0")
                border.width: 1
                border.color: Colours.colours.outline

                CsStateLayer {
                    anchors.fill: parent
                    radius: parent.radius
                    onClicked: root.colorRequested()
                }
            }

            RowLayout {
                spacing: Tokens.spacing.extraSmall

                Item {
                    id: minusButton

                    readonly property real contentHeight: Tokens.font.body.medium.pointSize * 2
                    implicitWidth: implicitHeight
                    implicitHeight: contentHeight % 2 !== 0 ? contentHeight + 1 : contentHeight
                    opacity: root.dpi > 50 ? 1 : 0.38

                    Rectangle {
                        anchors.fill: parent
                        radius: Tokens.rounding.full
                        topRightRadius: minusLayer.pressed ? Tokens.rounding.small : Tokens.rounding.extraSmall
                        bottomRightRadius: minusLayer.pressed ? Tokens.rounding.small : Tokens.rounding.extraSmall
                        color: Colours.layer(Colours.colours.surfaceContainerHighest, 2)
                    }

                    CsIcon {
                        id: minusIcon

                        anchors.centerIn: parent
                        text: "remove"
                        fill: 1
                        color: Colours.colours.onSurface
                    }

                    CsStateLayer {
                        id: minusLayer

                        anchors.fill: parent
                        radius: Tokens.rounding.full
                        topRightRadius: Tokens.rounding.extraSmall
                        bottomRightRadius: Tokens.rounding.extraSmall
                        enabled: root.dpi > 50
                        color: Colours.colours.onSurface
                        onClicked: root.dpiCommitted(Math.max(50, root.dpi - 50))
                    }

                    Timer {
                        id: minusRepeat

                        interval: 400
                        repeat: true
                        onTriggered: {
                            interval = 50;
                            root.dpiCommitted(Math.max(50, root.dpi - 50));
                        }
                    }

                    Connections {
                        target: minusLayer
                        function onPressedChanged(): void {
                            if (minusLayer.pressed && root.dpi > 50) {
                                minusRepeat.interval = 400;
                                minusRepeat.restart();
                            } else {
                                minusRepeat.stop();
                            }
                        }
                    }
                }

                Rectangle {
                    id: valueBox

                    implicitWidth: Tokens.font.body.medium.pointSize * 4.5
                    implicitHeight: plusButton.implicitHeight
                    radius: Tokens.rounding.extraSmall
                    color: Colours.layer(Colours.colours.surfaceContainerHighest, 2)

                    TextInput {
                        id: valueInput

                        anchors.fill: parent
                        anchors.leftMargin: Tokens.padding.medium
                        anchors.rightMargin: Tokens.padding.medium
                        horizontalAlignment: TextInput.AlignHCenter
                        verticalAlignment: TextInput.AlignVCenter
                        color: Colours.colours.onSurface
                        selectionColor: Colours.colours.primary
                        selectedTextColor: Colours.colours.onPrimary
                        font: Tokens.font.body.medium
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

                    readonly property real contentHeight: Tokens.font.body.medium.pointSize * 2
                    implicitWidth: implicitHeight
                    implicitHeight: contentHeight % 2 !== 0 ? contentHeight + 1 : contentHeight
                    opacity: root.dpi < 30000 ? 1 : 0.38

                    Rectangle {
                        anchors.fill: parent
                        radius: Tokens.rounding.full
                        topLeftRadius: plusLayer.pressed ? Tokens.rounding.small : Tokens.rounding.extraSmall
                        bottomLeftRadius: plusLayer.pressed ? Tokens.rounding.small : Tokens.rounding.extraSmall
                        color: Colours.layer(Colours.colours.surfaceContainerHighest, 2)
                    }

                    CsIcon {
                        id: plusIcon

                        anchors.centerIn: parent
                        text: "add"
                        fill: 1
                        color: Colours.colours.onSurface
                    }

                    CsStateLayer {
                        id: plusLayer

                        anchors.fill: parent
                        radius: Tokens.rounding.full
                        topLeftRadius: Tokens.rounding.extraSmall
                        bottomLeftRadius: Tokens.rounding.extraSmall
                        enabled: root.dpi < 30000
                        color: Colours.colours.onSurface
                        onClicked: root.dpiCommitted(Math.min(30000, root.dpi + 50))
                    }

                    Timer {
                        id: plusRepeat

                        interval: 400
                        repeat: true
                        onTriggered: {
                            interval = 50;
                            root.dpiCommitted(Math.min(30000, root.dpi + 50));
                        }
                    }

                    Connections {
                        target: plusLayer
                        function onPressedChanged(): void {
                            if (plusLayer.pressed && root.dpi < 30000) {
                                plusRepeat.interval = 400;
                                plusRepeat.restart();
                            } else {
                                plusRepeat.stop();
                            }
                        }
                    }
                }
            }
        }

        CsSlider {
            Layout.fillWidth: true
            stops: [50, 100, 200, 400, 800, 1600, 3200, 6400, 12800, 30000]
            integerStops: true
            value: root.dpi
            onMoved: value => root.dpiCommitted(Math.max(50, Math.min(30000, Math.round(value / 50) * 50)))
        }
    }
}
