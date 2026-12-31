// SPDX-License-Identifier: GPL-3.0-or-later
//
// Modal card used by the add and settings dialogs.

import QtQuick
import QtQuick.Window
import Caelestia.Config

Item {
    id: root

    readonly property var pal: Colours

    default property alias content: body.data
    property string title: ""
    property bool open: false
    // Dialogs that carry a connected list sit on the page surface; alerts keep
    // the raised surface.
    property color cardColor: root.pal.ready ? root.pal.layer(root.pal.colours.surfaceContainerHigh, 0) : "transparent"
    signal closed()

    visible: open
    x: 0
    y: 0
    width: root.Window.window ? root.Window.window.width : 0
    height: root.Window.window ? root.Window.window.height : 0
    z: 1000

    // PageScroll forwards its children into a layout; reparent the modal to
    // the window overlay so it covers the whole window and never takes a slot.
    function attachOverlay() {
        if (root.Window.window && root.parent !== root.Window.window.contentItem)
            root.parent = root.Window.window.contentItem;
    }

    function prepareOpen(): void {
        attachOverlay();
        Qt.callLater(() => closeButton.forceActiveFocus());
    }

    Component.onCompleted: attachOverlay()
    onOpenChanged: {
        if (open)
            prepareOpen();
    }

    focus: open
    Accessible.role: Accessible.Dialog
    Accessible.name: root.title
    Keys.onPressed: event => {
        if (event.key === Qt.Key_Escape) {
            root.closed();
            event.accepted = true;
        }
    }

    Rectangle {
        anchors.fill: parent
        color: Qt.alpha(root.pal.light ? root.pal.colours.onSurface : root.pal.colours.surfaceContainerLowest, 0.45)

        MouseArea {
            anchors.fill: parent
            onClicked: root.closed()
        }
    }

    Rectangle {
        id: card

        anchors.centerIn: parent
        // MD3 basic dialog: up to 560 dp wide.
        width: Math.min(Tokens.font.body.medium.pointSize * 40, parent.width - Tokens.padding.extraLarge * 4)
        height: column.implicitHeight + Tokens.padding.extraLarge * 2
        radius: Tokens.rounding.extraLarge
        color: root.cardColor

        MouseArea {
            anchors.fill: parent
        }

        Column {
            id: column

            anchors.fill: parent
            anchors.margins: Tokens.padding.extraLarge
            spacing: Tokens.spacing.medium

            Row {
                width: parent.width
                spacing: Tokens.spacing.small

                Text {
                    width: parent.width - closeButton.width - Tokens.spacing.small
                    text: root.title
                    color: root.pal.colours.onSurface
                    font: Tokens.font.title.medium
                    elide: Text.ElideRight
                }

                CsButton {
                    id: closeButton
                    flat: true
                    icon: "close"
                    iconFill: 0
                    implicitWidth: implicitHeight
                    onClicked: root.closed()
                }
            }

            Column {
                id: body

                width: parent.width
                spacing: Tokens.spacing.medium
            }
        }
    }
}
