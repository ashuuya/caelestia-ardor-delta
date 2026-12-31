// SPDX-License-Identifier: GPL-3.0-or-later
//
// Dropdown menu, ported from Caelestia's Menu.qml: a full-window click catcher,
// an elevated surface attached to its button, scale-in from the anchor edge.

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import Caelestia.Config

MouseArea {
    id: root

    enum Side {
        Top,
        Bottom,
        Left,
        Right
    }

    required property Item attachTo
    property int attachSideX: CsMenu.Right
    property int attachSideY: CsMenu.Bottom
    property int thisSideX: CsMenu.Right
    property int thisSideY: CsMenu.Top
    property real marginX
    property real marginY

    property var options: []
    property var activeValue
    property bool expanded
    property int highlightIndex: 0
    property Item focusOwner: null

    signal selected(var value)

    anchors.fill: parent
    z: 1000

    // The window pointer exists only once the anchor item is in the scene;
    // attach on open so a menu created while the window is hidden still works.
    function attachToOverlay(): void {
        const overlay = root.attachTo ? root.attachTo.QsWindow.contentItem : null;
        if (overlay && root.parent !== overlay)
            root.parent = overlay;
        root.updateAnchors();
        Qt.callLater(root.updateAnchors);
    }

    function updateAnchors(): void {
        if (!root.attachTo || !root.parent || !root.scroller)
            return;
        root.anchorTopLeft = root.attachTo.mapToItem(root.parent, 0, 0);
        root.anchorBottomRight = root.attachTo.mapToItem(root.parent, root.attachTo.width, root.attachTo.height);
    }

    onExpandedChanged: {
        if (expanded) {
            root.attachToOverlay();
            let index = 0;
            for (let i = 0; i < root.options.length; ++i) {
                if (root.options[i].value === root.activeValue) {
                    index = i;
                    break;
                }
            }
            root.highlightIndex = index;
            root.ensureHighlightVisible();
            Qt.callLater(() => {
                scroll.contentY = 0;
                root.forceActiveFocus();
            });
        } else if (root.focusOwner && root.focusOwner.visible) {
            root.focusOwner.forceActiveFocus();
        }
    }

    activeFocusOnTab: root.visible && root.expanded
    Accessible.role: Accessible.PopupMenu
    focus: root.expanded

    function chooseIndex(index): void {
        if (index < 0 || index >= root.options.length)
            return;
        root.highlightIndex = index;
        root.selected(root.options[index].value);
        root.expanded = false;
    }

    function ensureHighlightVisible(): void {
        if (!scroll || root.options.length === 0)
            return;
        const top = root.highlightIndex * root.rowHeight;
        const bottom = top + root.rowHeight;
        if (top < scroll.contentY)
            scroll.contentY = top;
        else if (bottom > scroll.contentY + scroll.height)
            scroll.contentY = bottom - scroll.height;
    }

    Keys.onPressed: event => {
        if (!root.expanded || root.options.length === 0)
            return;
        const last = root.options.length - 1;
        if (event.key === Qt.Key_Down || event.key === Qt.Key_Right) {
            root.highlightIndex = Math.min(last, root.highlightIndex + 1);
            root.ensureHighlightVisible();
            event.accepted = true;
        } else if (event.key === Qt.Key_Up || event.key === Qt.Key_Left) {
            root.highlightIndex = Math.max(0, root.highlightIndex - 1);
            root.ensureHighlightVisible();
            event.accepted = true;
        } else if (event.key === Qt.Key_Home) {
            root.highlightIndex = 0;
            root.ensureHighlightVisible();
            event.accepted = true;
        } else if (event.key === Qt.Key_End) {
            root.highlightIndex = last;
            root.ensureHighlightVisible();
            event.accepted = true;
        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
            root.chooseIndex(root.highlightIndex);
            event.accepted = true;
        } else if (event.key === Qt.Key_Escape || event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) {
            root.expanded = false;
            event.accepted = true;
        }
    }

    // notify TransformWatcher; the anchor points depend on its offset so they
    // follow the button while the list scrolls.
    readonly property var scroller: {
        let p = root.attachTo ? root.attachTo.parent : null;
        while (p && !(p instanceof Flickable))
            p = p.parent;
        return p;
    }
    property point anchorTopLeft: Qt.point(0, 0)
    property point anchorBottomRight: Qt.point(0, 0)

    onScrollerChanged: root.updateAnchors()

    Connections {
        target: root.scroller

        function onContentXChanged() { root.updateAnchors(); }
        function onContentYChanged() { root.updateAnchors(); }
    }

    enabled: expanded
    hoverEnabled: expanded
    cursorShape: expanded ? Qt.ArrowCursor : undefined
    onClicked: expanded = false

    opacity: expanded ? 1 : 0
    // Layer only while fading; 20 closed menus would otherwise each hold a full-window texture.
    layer.enabled: opacity > 0 && opacity < 1

    Behavior on opacity {
        NumberAnimation {
            duration: Tokens.anim.durations.expressiveDefaultEffects
            easing: Tokens.anim.expressiveDefaultEffects
        }
    }

    TransformWatcher {
        a: root.parent
        b: root.attachTo
        onTransformChanged: root.updateAnchors()
    }
    // TransformWatcher above forces these bindings to re-evaluate on moves.

    readonly property real windowWidth: root.parent ? root.parent.width : root.width
    readonly property real windowHeight: root.parent ? root.parent.height : root.height
    readonly property real gap: Tokens.spacing.small
    readonly property real edge: Tokens.spacing.small
    readonly property real contentPadding: Tokens.padding.extraSmall
    readonly property real rowHeight: root.options.length > 0 && column.implicitHeight > 0
        ? column.implicitHeight / root.options.length
        : Tokens.font.body.medium.pointSize * 2 + Tokens.padding.medium * 2
    readonly property real fullMenuHeight: column.implicitHeight + root.contentPadding * 2
    readonly property real belowSpace: root.windowHeight - root.anchorBottomRight.y - root.gap - root.edge
    readonly property real aboveSpace: root.anchorTopLeft.y - root.gap - root.edge
    // Below by default; flip above when the trigger is closer than two rows
    // to the bottom edge of the window.
    readonly property bool openAbove: root.belowSpace < root.rowHeight * 2
    readonly property real availableHeight: Math.max(root.rowHeight, root.openAbove ? root.aboveSpace : root.belowSpace)
    readonly property real menuHeight: Math.min(root.fullMenuHeight, root.availableHeight)
    readonly property real menuWidth: Math.max(root.attachTo ? root.attachTo.width : 0, column.implicitWidth + root.contentPadding * 2)
    readonly property real menuX: {
        const maxX = Math.max(root.edge, root.windowWidth - root.menuWidth - root.edge);
        return Math.min(maxX, Math.max(root.edge, root.anchorBottomRight.x - root.menuWidth));
    }
    readonly property real menuY: root.openAbove
        ? root.anchorTopLeft.y - root.gap - root.menuHeight
        : root.anchorBottomRight.y + root.gap

    Rectangle {
        id: menu

        x: root.menuX
        y: root.menuY
        width: root.menuWidth
        height: root.menuHeight

        radius: Tokens.rounding.large
        color: Colours.colours.surfaceContainerLow
        // The closing surface still animates its scale for a moment; without this
        // it keeps swallowing clicks on whatever lies under it.
        enabled: root.expanded

        RectangularShadow {
            anchors.fill: menu
            radius: menu.radius
            blur: 6.6
            spread: -0.8
            offset: Qt.vector2d(0, 1.5)
            color: Qt.alpha(Colours.light ? Colours.colours.onSurface : Colours.colours.surfaceContainerLowest, 0.7)
        }

        transform: Scale {
            yScale: root.expanded ? 1 : 0.1
            origin.y: root.openAbove ? menu.height : 0

            Behavior on yScale {
                NumberAnimation {
                    duration: Tokens.anim.durations.expressiveDefaultSpatial
                    easing: Tokens.anim.expressiveDefaultSpatial
                }
            }
        }

        Flickable {
            id: scroll

            anchors.fill: parent
            anchors.margins: root.contentPadding
            contentWidth: width
            contentHeight: column.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            flickableDirection: Flickable.VerticalFlick
            interactive: contentHeight > height

            WheelHandler {
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                onWheel: event => {
                    const maxY = Math.max(0, scroll.contentHeight - scroll.height);
                    const delta = (event.angleDelta.y / 120) * root.rowHeight;
                    scroll.contentY = Math.max(0, Math.min(maxY, scroll.contentY - delta));
                    event.accepted = true;
                }
            }

            ColumnLayout {
                id: column

                width: scroll.width
                spacing: 0

                Repeater {
                    id: repeater

                model: root.options

                Rectangle {
                    id: item

                    required property int index
                    required property var modelData
                    readonly property bool active: modelData.value === root.activeValue
                    readonly property bool highlighted: item.index === root.highlightIndex
                    readonly property bool emphasized: item.active || item.highlighted

                    Layout.fillWidth: true
                    implicitWidth: row.implicitWidth + Tokens.padding.medium * 2
                    implicitHeight: row.implicitHeight + Tokens.padding.medium * 2

                    radius: emphasized ? Tokens.rounding.medium : Tokens.rounding.extraSmall
                    topLeftRadius: index === 0 ? Tokens.rounding.medium : radius
                    topRightRadius: index === 0 ? Tokens.rounding.medium : radius
                    bottomLeftRadius: index === repeater.count - 1 ? Tokens.rounding.medium : radius
                    bottomRightRadius: index === repeater.count - 1 ? Tokens.rounding.medium : radius

                    color: Qt.alpha(Colours.colours.tertiaryContainer, emphasized ? 1 : 0)

                    Behavior on radius {
                        NumberAnimation {
                            duration: Tokens.anim.durations.expressiveDefaultSpatial
                            easing: Tokens.anim.expressiveDefaultSpatial
                        }
                    }

                    CsStateLayer {
                        anchors.fill: parent
                        radius: item.radius
                        topLeftRadius: item.topLeftRadius
                        topRightRadius: item.topRightRadius
                        bottomLeftRadius: item.bottomLeftRadius
                        bottomRightRadius: item.bottomRightRadius
                        color: item.emphasized ? Colours.colours.onTertiaryContainer : Colours.colours.onSurface
                        enabled: root.expanded
                        onClicked: root.chooseIndex(item.index)
                    }

                    RowLayout {
                        id: row

                        anchors.fill: parent
                        anchors.margins: Tokens.padding.medium
                        spacing: Tokens.spacing.small

                        CsIcon {
                            Layout.alignment: Qt.AlignVCenter
                            visible: !!item.modelData.icon
                            text: item.modelData.icon ?? ""
                            color: item.emphasized ? Colours.colours.onTertiaryContainer : Colours.colours.onSurfaceVariant
                        }

                        Text {
                            Layout.alignment: Qt.AlignVCenter
                            Layout.fillWidth: true
                            text: item.modelData.text ?? ""
                            color: item.emphasized ? Colours.colours.onTertiaryContainer : Colours.colours.onSurface
                            font: Tokens.font.body.medium
                            elide: Text.ElideRight
                        }
                    }
                }
            }
        }
    }
}

}
