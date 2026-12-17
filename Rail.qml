// SPDX-License-Identifier: GPL-3.0-or-later
//
// Navigation rail: device identity and status on top, sections below.

import QtQuick
pragma ComponentBehavior: Bound
import QtQuick.Layouts
import Quickshell
import Caelestia.Config

Item {
    id: root

    property string current: "sensor"
    signal selected(string id)

    property bool doneFakeFlick: false

    readonly property var navItems: [
        { id: "sensor", icon: "mouse", label: I18n.t("Сенсор"), description: I18n.t("DPI, опрос, LOD, трекинг") },
        { id: "response", icon: "speed", label: I18n.t("Отклик"), description: I18n.t("Клик, сон, индикатор DPI") },
        { id: "buttons", icon: "sports_esports", label: I18n.t("Кнопки"), description: I18n.t("Назначение кнопок мыши") },
        { id: "settings", icon: "settings", label: I18n.t("Настройки"), description: I18n.t("Интерфейс, паспорт, бэкапы") }
    ]

    RowLayout {
        id: header

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        spacing: Tokens.spacing.medium

        Rectangle {
            implicitWidth: Tokens.font.body.medium.pointSize * 2.4
            implicitHeight: implicitWidth
            radius: Tokens.rounding.full
            color: Colours.layer(Colours.colours.surfaceContainerHigh, 1)

            CsIcon {
                anchors.centerIn: parent
                text: "mouse"
                color: Colours.colours.primary
                fontStyle: Tokens.font.icon.medium
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0

            Text {
                Layout.fillWidth: true
                text: "Ardor"
                color: Colours.colours.onSurface
                font: Tokens.font.title.small
                elide: Text.ElideRight
            }

            Text {
                Layout.fillWidth: true
                text: "by DNS"
                color: Colours.colours.onSurfaceVariant
                font: Tokens.font.label.small
                elide: Text.ElideRight
            }
        }
    }

    Flickable {
        id: navFlick

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: header.bottom
        anchors.topMargin: Tokens.spacing.large
        anchors.bottom: parent.bottom
        clip: true
        contentWidth: width
        contentHeight: navColumn.implicitHeight
        maximumFlickVelocity: 3000
        flickableDirection: Flickable.VerticalFlick
        boundsBehavior: Flickable.DragAndOvershootBounds

        readonly property real topFadeOpacity: navFadeShouldBeActive(true) ? 0 : 1
        readonly property real bottomFadeOpacity: navFadeShouldBeActive(false) ? 0 : 1

        function navFadeShouldBeActive(isStart: bool): bool {
            // Same rule as Caelestia's VerticalFadeFlickable: while the content
            // is shorter than the viewport, hide the fade once rebound starts.
            if (contentHeight < height && rebound.running && ((isStart ? verticalOvershoot > 0 : verticalOvershoot < 0)))
                return false;
            if (isStart)
                return visibleArea.yPosition > 0;
            return visibleArea.yPosition + visibleArea.heightRatio < 1;
        }

        // StyledFlickable rebound, including the settling fake flick that makes
        // a fitting list return to rest instead of leaving residual overshoot.
        rebound: Transition {
            NumberAnimation {
                properties: "x,y"
                duration: Tokens.anim.durations.expressiveDefaultSpatial
                easing: Tokens.anim.expressiveDefaultSpatial
            }

            onRunningChanged: {
                if (!running && !root.doneFakeFlick) {
                    root.doneFakeFlick = true;
                    navFlick.flick(1, 1);
                    navFlick.flick(-1, -1);
                    Qt.callLater(() => navFlick.cancelFlick());
                }
            }
        }

        Timer {
            running: root.doneFakeFlick
            interval: 10
            onTriggered: root.doneFakeFlick = false
        }

        layer.enabled: true
        layer.effect: CsFadeMask {
            topOpacity: navFlick.topFadeOpacity
            bottomOpacity: navFlick.bottomFadeOpacity
        }

        ColumnLayout {
            id: navColumn

            width: navFlick.width
            spacing: Tokens.spacing.extraSmall

            Repeater {
            model: root.navItems

            delegate: Rectangle {
                id: navItem

                required property var modelData
                required property int index

                readonly property bool active: root.current === navItem.modelData.id
                readonly property bool first: navItem.index === 0
                readonly property bool last: navItem.index === root.navItems.length - 1

                activeFocusOnTab: true
                border.width: navItem.activeFocus ? 2 : 0
                border.color: Colours.colours.primary
                Accessible.role: Accessible.Button
                Accessible.name: navItem.modelData.label
                Accessible.onPressAction: root.selected(navItem.modelData.id)
                Keys.onPressed: event => {
                    if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
                        root.selected(navItem.modelData.id);
                        event.accepted = true;
                    }
                }

                Layout.fillWidth: true
                implicitHeight: navRow.implicitHeight + Tokens.padding.large * 2
                color: navItem.active ? Colours.colours.secondaryContainer : Colours.layer(Colours.colours.surfaceContainerHigh, 2)
                topLeftRadius: stateLayer.pressed ? Tokens.rounding.medium : navItem.active ? Tokens.rounding.extraLargeIncreased : navItem.first ? Tokens.rounding.extraLarge : Tokens.rounding.extraSmall
                topRightRadius: navItem.topLeftRadius
                bottomLeftRadius: stateLayer.pressed ? Tokens.rounding.medium : navItem.active ? Tokens.rounding.extraLargeIncreased : navItem.last ? Tokens.rounding.extraLarge : Tokens.rounding.extraSmall
                bottomRightRadius: navItem.bottomLeftRadius

                Behavior on topLeftRadius {
                    NumberAnimation {
                        duration: Tokens.anim.durations.expressiveFastEffects
                        easing: Tokens.anim.standard
                    }
                }

                Behavior on topRightRadius {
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

                Behavior on bottomRightRadius {
                    NumberAnimation {
                        duration: Tokens.anim.durations.expressiveFastEffects
                        easing: Tokens.anim.standard
                    }
                }

                Behavior on color {
                    ColorAnimation {
                        duration: Tokens.anim.durations.normal
                        easing: Tokens.anim.standard
                    }
                }

                CsStateLayer {
                    id: stateLayer

                    anchors.fill: parent
                    topLeftRadius: navItem.topLeftRadius
                    topRightRadius: navItem.topRightRadius
                    bottomLeftRadius: navItem.bottomLeftRadius
                    bottomRightRadius: navItem.bottomRightRadius
                    color: navItem.active ? Colours.colours.onSecondaryContainer : Colours.colours.onSurface
                    onClicked: root.selected(navItem.modelData.id)
                }

                RowLayout {
                    id: navRow

                    anchors.fill: parent
                    anchors.margins: Tokens.padding.large
                    spacing: Tokens.spacing.medium

                    Rectangle {
                        Layout.fillHeight: true
                        Layout.topMargin: -1
                        Layout.bottomMargin: -1
                        implicitWidth: height
                        radius: Tokens.rounding.full
                        color: navItem.active ? Colours.colours.primary : Colours.colours.secondaryContainer

                        CsIcon {
                            anchors.centerIn: parent
                            text: navItem.modelData.icon
                            color: navItem.active ? Colours.colours.onPrimary : Colours.colours.onSecondaryContainer
                            fill: navItem.active ? 1 : 0
                            grade: 25
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0

                        Text {
                            Layout.fillWidth: true
                            text: navItem.modelData.label
                            color: Colours.colours.onSurface
                            font: Tokens.font.body.medium
                            elide: Text.ElideRight
                        }

                        Text {
                            Layout.fillWidth: true
                            text: navItem.modelData.description
                            color: Colours.colours.onSurfaceVariant
                            font: Tokens.font.label.small
                            elide: Text.ElideRight
                        }
                    }
                }
            }
        }
        }
    }
}
