// SPDX-License-Identifier: GPL-3.0-or-later
//
// Small MD3-styled button: text, icon or both.

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import "extern/caelestia-palette"

Rectangle {
    id: root

    readonly property var pal: CaelestiaPalette
    readonly property bool ready: root.pal.ready

    property string text: ""
    property string icon: ""
    property bool primary: false
    property bool danger: false
    property bool tonal: false
    property bool radiusMorph: true
    property bool flat: false
    property real iconFill: 1
    // Overrides the derived content colour; transparent means "use the role".
    property color foreground: "transparent"
    property real stateLayerOpacity: 1
    readonly property bool hovered: stateLayer.containsMouse
    signal clicked()

    Accessible.role: Accessible.Button
    Accessible.name: root.text
    Accessible.onPressAction: if (root.enabled) root.clicked()

    activeFocusOnTab: root.visible && root.enabled
    Keys.onPressed: event => {
        if (event.key === Qt.Key_Space || event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            if (root.enabled)
                root.clicked();
            event.accepted = true;
        }
    }

    readonly property bool iconOnly: root.text === "" && root.icon !== ""
    readonly property color contentColor: root.foreground.a > 0 ? root.foreground
        : !root.enabled ? Qt.alpha(root.pal.colours.onSurface, 0.38)
        : root.primary ? root.pal.colours.onPrimary : root.danger ? root.pal.colours.onError : root.tonal ? root.pal.colours.onSecondaryContainer : root.pal.colours.onSurface

    // Even height and square footprint for icon-only, like Caelestia's IconButton.
    implicitHeight: {
        const h = row.implicitHeight + Tokens.padding.small * 2;
        return h % 2 !== 0 ? h + 1 : h;
    }
    implicitWidth: root.iconOnly ? root.implicitHeight : row.implicitWidth + Tokens.padding.medium * 2
    // MD3 Expressive: round at rest, square while held.
    radius: root.radiusMorph && stateLayer.pressed ? Tokens.rounding.large : Tokens.rounding.full
    color: {
        if (!root.ready || root.flat)
            return "transparent";
        if (!root.enabled)
            return Qt.alpha(root.pal.colours.onSurface, 0.12);
        if (root.primary)
            return root.pal.colours.primary;
        if (root.danger)
            return root.pal.colours.error;
        if (root.tonal)
            return root.pal.layer(root.pal.colours.secondaryContainer, 0);
        return root.pal.layer(root.pal.colours.surfaceContainerHigh, 0);
    }

    Behavior on radius {
        NumberAnimation {
            duration: Tokens.anim.durations.expressiveFastEffects
            easing: Tokens.anim.standard
        }
    }

    CsStateLayer {
        id: stateLayer

        anchors.fill: parent
        radius: root.radius
        enabled: root.enabled
        opacity: root.stateLayerOpacity
        shapeMorph: root.radiusMorph
        color: root.primary ? root.pal.colours.onPrimary : root.danger ? root.pal.colours.onError : root.tonal ? root.pal.colours.onSecondaryContainer : root.pal.colours.onSurface
        onClicked: root.clicked()
    }

    RowLayout {
        id: row

        anchors.centerIn: parent
        spacing: Tokens.spacing.small

        CsIcon {
            Layout.alignment: Qt.AlignVCenter
            visible: root.icon !== ""
            text: root.icon
            fill: root.iconFill
            color: root.contentColor
        }

        Text {
            Layout.alignment: Qt.AlignVCenter
            visible: root.text !== ""
            text: root.text
            font: Tokens.font.label.medium
            color: root.contentColor
        }
    }
}
