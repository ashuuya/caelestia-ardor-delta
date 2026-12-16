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

                CsButton {
                    icon: "remove"
                    tonal: true
                    enabled: root.dpi > 50
                    implicitWidth: implicitHeight
                    onClicked: root.dpiCommitted(Math.max(50, root.dpi - 50))
                }

                Rectangle {
                    implicitWidth: Math.max(Tokens.font.body.medium.pointSize * 4, valueText.implicitWidth + Tokens.padding.medium * 2)
                    implicitHeight: plusButton.implicitHeight
                    radius: Tokens.rounding.full
                    color: Colours.layer(Colours.colours.surfaceContainerHighest, 2)

                    Text {
                        id: valueText

                        anchors.centerIn: parent
                        text: String(root.dpi)
                        color: Colours.colours.onSurface
                        font: Tokens.font.label.medium
                    }
                }

                CsButton {
                    id: plusButton
                    icon: "add"
                    tonal: true
                    enabled: root.dpi < 30000
                    implicitWidth: implicitHeight
                    onClicked: root.dpiCommitted(Math.min(30000, root.dpi + 50))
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
