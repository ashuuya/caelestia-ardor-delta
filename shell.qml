// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
//
// Entry point. The window exists only when the Caelestia palette is readable;
// otherwise the app says why instead of inventing colours.

import QtQuick
import Quickshell
import Quickshell.Io
import Caelestia.Config

ShellRoot {
    id: root

    readonly property var palette: Colours
    property bool _quitting: false

    Loader {
        id: windowLoader
        active: root.palette.ready
        sourceComponent: windowComponent
    }

    Loader {
        active: !root.palette.ready
        sourceComponent: paletteError
    }

    Component {
        id: windowComponent

        MainWindow {
            onQuitRequested: root.quitApp()
        }
    }

    Component {
        id: paletteError

        FloatingWindow {
            id: errorWindow

            title: "Ardor Delta"
            implicitWidth: Tokens.sizes.nexus.minWidth
            implicitHeight: Tokens.sizes.nexus.minHeight
            visible: true

            SystemPalette {
                id: systemPalette
            }

            Rectangle {
                anchors.fill: parent
                color: systemPalette.window

                Column {
                    anchors.centerIn: parent
                    width: parent.width - Tokens.padding.extraLarge * 2
                    spacing: Tokens.spacing.medium

                    Text {
                        width: parent.width
                        text: "Ardor Delta"
                        color: systemPalette.windowText
                        font: Tokens.font.title.builders.large.weight(Font.Bold).build()
                    }

                    Text {
                        width: parent.width
                        text: root.palette.error
                        color: systemPalette.windowText
                        font: Tokens.font.body.medium
                        wrapMode: Text.WordWrap
                    }
                }
            }
        }
    }

    IpcHandler {
        target: "caelestia-ardor-delta"

        function show(): void {
            if (!root._quitting && windowLoader.item)
                (windowLoader.item as MainWindow).showWindow();
        }

        function hide(): void {
            if (windowLoader.item)
                (windowLoader.item as MainWindow).hideWindow();
        }

        function toggle(): void {
            if (!root._quitting && windowLoader.item)
                (windowLoader.item as MainWindow).toggleWindow();
        }

        function quit(): void {
            root.quitApp();
        }
    }

    function quitApp(): void {
        if (root._quitting)
            return;
        root._quitting = true;
        if (windowLoader.item)
            (windowLoader.item as MainWindow).visible = false;
        Quickshell.execDetached(["kill", "-TERM", String(Quickshell.processId)]);
    }
}
