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

    function commitText(text) {
        const n = Number(String(text).replace(/[^0-9]/g, ""));
        if (!isFinite(n) || n <= 0)
            return;
        const snapped = Math.max(50, Math.min(30000, Math.round(n / 50) * 50));
        root.dpiCommitted(snapped);
    }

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

            CsTextField {
                Layout.preferredWidth: Tokens.font.body.medium.pointSize * 6
                text: String(root.dpi)
                placeholder: "DPI"
                notch: root.color
                onEdited: root.edited()
                onAccepted: root.commitText(text)
                onEditingFinished: root.commitText(text)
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
