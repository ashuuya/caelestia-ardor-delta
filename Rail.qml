// SPDX-License-Identifier: GPL-3.0-or-later
//
// Navigation rail: device identity and status on top, sections below.

import QtQuick
import QtQuick.Layouts
import Quickshell
import Caelestia.Config

Item {
    id: root

    property string current: "sensor"
    signal selected(string id)

    readonly property var navItems: [
        { id: "sensor", icon: "mouse", label: I18n.t("Сенсор"), description: I18n.t("DPI, опрос, LOD, трекинг") },
        { id: "response", icon: "speed", label: I18n.t("Отклик"), description: I18n.t("Клик, сон, индикатор DPI") },
        { id: "buttons", icon: "sports_esports", label: I18n.t("Кнопки и память"), description: I18n.t("Назначения и бэкапы") }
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
                text: "Ardor Delta"
                color: Colours.colours.onSurface
                font: Tokens.font.title.small
                elide: Text.ElideRight
            }

            Text {
                Layout.fillWidth: true
                text: "ARDW-DT3950-WT · PAW3950"
                color: Colours.colours.onSurfaceVariant
                font: Tokens.font.label.small
                elide: Text.ElideRight
            }
        }
    }

    Rectangle {
        id: deviceCard

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: header.bottom
        anchors.topMargin: Tokens.spacing.large
        implicitHeight: info.implicitHeight + Tokens.padding.medium * 2
        radius: Tokens.rounding.large
        color: Colours.layer(Colours.colours.surfaceContainerHigh, 1)

        ColumnLayout {
            id: info

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.margins: Tokens.padding.medium
            spacing: Tokens.spacing.extraSmall

            Text {
                Layout.fillWidth: true
                text: AppState.asleep ? I18n.t("Сон 2.4G") : AppState.live ? AppState.status.connection : (AppState.loading ? I18n.t("Опрос…") : I18n.t("Нет связи"))
                color: AppState.live ? Colours.colours.onSurface : Colours.colours.error
                font: Tokens.font.label.medium
                elide: Text.ElideRight
            }

            Text {
                Layout.fillWidth: true
                visible: AppState.live
                text: AppState.live ? `${AppState.status.firmware} · CID ${AppState.status.cid} · MID ${AppState.status.mid}` : ""
                color: Colours.colours.onSurfaceVariant
                font: Tokens.font.label.small
                elide: Text.ElideRight
            }

            Text {
                Layout.fillWidth: true
                visible: AppState.live
                text: AppState.live ? `${AppState.status.batteryPercent}% · ${AppState.status.batteryMv} ` + I18n.t("мВ · ") + I18n.t(AppState.status.batteryCharging ? "заряжается" : "разрядка") : ""
                color: Colours.colours.onSurfaceVariant
                font: Tokens.font.label.small
                elide: Text.ElideRight
            }
        }
    }

    ColumnLayout {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: deviceCard.bottom
        anchors.topMargin: Tokens.spacing.large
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

    CsButton {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        text: I18n.t("Обновить")
        icon: "refresh"
        flat: true
        enabled: !AppState.busy
        onClicked: AppState.refresh()
    }
}
