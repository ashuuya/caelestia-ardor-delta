// SPDX-License-Identifier: GPL-3.0-or-later
//
// One connected settings row: label and description on the left, control on the
// right. Rows stack with a one-pixel gap and share rounded corners at the ends.

import QtQuick
import QtQuick.Layouts
import Caelestia.Config

Rectangle {
    id: root

    default property alias control: slot.data
    property string label: ""
    property string description: ""
    property bool first: false
    property bool last: false
    property bool interactive: false
    property bool divided: false

    Layout.fillWidth: true
    implicitWidth: Tokens.font.body.medium.pointSize * 24
    implicitHeight: layout.implicitHeight + Tokens.padding.medium * 2
    color: root.divided ? "transparent" : Colours.layer(Colours.colours.surfaceContainerHigh, 1)
    topLeftRadius: root.divided ? 0 : (stateLayer.pressed ? Tokens.rounding.large : (root.first ? Tokens.rounding.extraLarge : Tokens.rounding.extraSmall))
    topRightRadius: root.topLeftRadius
    bottomLeftRadius: root.divided ? 0 : (stateLayer.pressed ? Tokens.rounding.large : (root.last ? Tokens.rounding.extraLarge : Tokens.rounding.extraSmall))
    bottomRightRadius: root.bottomLeftRadius

    Behavior on topLeftRadius {
        NumberAnimation {
            duration: Tokens.anim.durations.expressiveFastEffects
            easing: Tokens.anim.standard
        }
    }

    Behavior on bottomLeftRadius {
        NumberAnimation {
            duration: Tokens.anim.durations.expressiveFastEffects
            easing: Tokens.anim.standard
        }
    }

    CsStateLayer {
        id: stateLayer

        anchors.fill: parent
        topLeftRadius: root.topLeftRadius
        topRightRadius: root.topRightRadius
        bottomLeftRadius: root.bottomLeftRadius
        bottomRightRadius: root.bottomRightRadius
        enabled: root.interactive
        visible: root.interactive
        onClicked: root.clicked()
    }

    Rectangle {
        visible: root.divided && !root.last
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.leftMargin: Tokens.padding.largeIncreased
        anchors.rightMargin: Tokens.padding.largeIncreased
        height: 1
        color: Colours.colours.outlineVariant
    }

    signal clicked()

    readonly property Item controlItem: slot.children.length > 0 ? slot.children[0] : null
    function isStretch(control): bool {
        return !!control && control.fillWidth === true;
    }
    readonly property real availableWidth: Math.max(0, root.width - Tokens.padding.largeIncreased * 2)
    readonly property real minTextWidth: Math.min(text.implicitWidth, Math.max(Tokens.font.body.medium.pointSize * 10, root.availableWidth * 0.35))
    // Side by side while the control fits next to a readable label; otherwise
    // the control moves to its own line and keeps the right edge.
    readonly property bool stacked: slot.implicitWidth + Tokens.spacing.medium + root.minTextWidth > root.availableWidth

    GridLayout {
        id: layout

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.leftMargin: Tokens.padding.largeIncreased
        anchors.rightMargin: Tokens.padding.largeIncreased
        anchors.topMargin: Tokens.padding.medium
        columns: root.stacked ? 1 : 2
        columnSpacing: Tokens.spacing.medium
        rowSpacing: Tokens.spacing.small

        ColumnLayout {
            id: text

            Layout.fillWidth: true
            Layout.column: 0
            Layout.row: 0
            Layout.alignment: Qt.AlignVCenter
            spacing: 0

            Text {
                Layout.fillWidth: true
                renderType: Text.NativeRendering
                textFormat: Text.PlainText
                text: root.label
                color: Colours.colours.onSurface
                font: Tokens.font.body.small
                elide: Text.ElideRight
            }

            Text {
                Layout.fillWidth: true
                visible: root.description !== ""
                text: root.description
                color: Colours.colours.outline
                font: Tokens.font.label.small
                elide: Text.ElideRight
            }
        }

        Item {
            id: slot

            readonly property bool stretch: root.isStretch(root.controlItem)
            Layout.column: root.stacked ? 0 : 1
            Layout.row: root.stacked ? 1 : 0
            Layout.fillWidth: root.stacked
            Layout.alignment: Qt.AlignVCenter
            implicitWidth: root.controlItem ? root.controlItem.implicitWidth : 0
            implicitHeight: root.controlItem ? root.controlItem.implicitHeight : 0

            Binding {
                target: root.controlItem
                property: "width"
                value: root.stacked && slot.stretch ? slot.width : Math.min(root.controlItem ? root.controlItem.implicitWidth : 0, slot.width)
                when: root.controlItem !== null && (root.stacked || root.controlItem.implicitWidth > slot.width)
                restoreMode: Binding.RestoreBindingOrValue
            }

            Binding {
                target: root.controlItem
                property: "x"
                value: root.stacked && !slot.stretch && root.controlItem ? Math.max(0, slot.width - root.controlItem.width) : 0
                when: root.stacked && root.controlItem !== null && !slot.stretch
                restoreMode: Binding.RestoreBindingOrValue
            }
        }
    }
}
