// SPDX-License-Identifier: GPL-3.0-or-later
//
// Main window: identity rail on the left, active settings page on the right,
// modelled on Caelestia Nexus.

import QtQuick
import QtQuick.Layouts
import Quickshell
import Caelestia.Blobs
import Caelestia.Config

FloatingWindow {
    id: win

    readonly property var palette: Colours
    readonly property int railWidth: Math.min(Tokens.sizes.nexus.maxNavWidth, Math.round(win.width / 3))
    readonly property int contentMax: Tokens.sizes.nexus.maxContentWidth
    readonly property color blobColour: Colours.layer(Colours.colours.surfaceContainerLow, 1)
    property string page: "sensor"

    signal quitRequested()

    title: "Ardor Delta"
    Config.screen: win.screen ? win.screen.name : ""
    Tokens.screen: win.screen ? win.screen.name : ""
    readonly property int naturalHeight: Math.round((win.screen ? win.screen.height : 1440) * Tokens.sizes.nexus.heightMult)
    readonly property int naturalWidth: Math.round(win.naturalHeight * Tokens.sizes.nexus.ratio)
    implicitWidth: win.naturalWidth
    implicitHeight: win.naturalHeight
    minimumSize: Qt.size(Tokens.sizes.nexus.minWidth, Tokens.sizes.nexus.minHeight)
    color: Colours.ready ? Colours.layer(Colours.colours.surface, 0) : "transparent"
    visible: true

    function showWindow(): void {
        win.visible = true;
    }

    function hideWindow(): void {
        win.visible = false;
    }

    function toggleWindow(): void {
        win.visible = !win.visible;
    }

    onClosed: win.hideWindow()

    Shortcut {
        sequences: ["Ctrl+Q"]
        onActivated: win.quitRequested()
    }

    Shortcut {
        sequences: ["Ctrl+R"]
        onActivated: AppState.refresh()
    }

    Shortcut {
        sequences: ["Ctrl+S"]
        onActivated: AppState.apply()
    }

    BlobGroup {
        id: blobGroup

        Tokens.screen: win.screen ? win.screen.name : ""
        smoothing: Tokens.rounding.medium
        color: win.blobColour
    }

    BlobInvertedRect {
        anchors.fill: parent
        group: blobGroup
        opacity: win.blobColour.a
        radius: Tokens.rounding.large
        borderLeft: rail.width + rail.anchors.margins * 2
        borderRight: Tokens.padding.medium
        borderTop: Tokens.padding.medium
        borderBottom: Tokens.padding.medium
    }

    Rail {
        id: rail

        anchors.left: parent.left
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.margins: Tokens.padding.large
        width: win.railWidth
        current: win.page
        onSelected: id => win.page = id
    }

    BlobRect {
        id: closeBlob

        anchors.right: parent.right
        anchors.top: parent.top
        group: blobGroup
        opacity: win.blobColour.a
        radius: Tokens.rounding.medium
        implicitWidth: closeButton.width + Tokens.padding.extraSmall * 2
        implicitHeight: closeButton.height + Tokens.padding.extraSmall
    }

    Item {
        id: closeButton

        anchors.centerIn: closeBlob
        implicitWidth: closeIcon.implicitHeight + Tokens.padding.extraSmall
        implicitHeight: implicitWidth
        scale: closeLayer.pressed ? 0.8 : 1

        Behavior on scale {
            NumberAnimation {
                duration: Tokens.anim.durations.expressiveFastEffects
                easing: Tokens.anim.standard
            }
        }

        CsStateLayer {
            id: closeLayer

            anchors.fill: parent
            color: closeLayer.containsMouse ? Colours.colours.error : Colours.colours.onSurfaceVariant
            stateOpacity: 0
            onClicked: win.hideWindow()
        }

        CsIcon {
            id: closeIcon

            anchors.centerIn: parent
            text: "close"
            fill: 0
            color: closeLayer.containsMouse ? Colours.colours.error : Colours.colours.onSurfaceVariant
        }
    }

    ColumnLayout {
        anchors.left: rail.right
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.leftMargin: rail.anchors.margins + anchors.margins
        anchors.margins: Tokens.padding.extraLarge
        spacing: Tokens.spacing.medium

        RowLayout {
            Layout.fillWidth: true
            Layout.rightMargin: closeBlob.implicitWidth + Tokens.padding.small
            spacing: Tokens.spacing.medium

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0

                Text {
                    Layout.fillWidth: true
                    text: win.page === "sensor" ? "Сенсор" : win.page === "response" ? "Отклик" : "Кнопки и память"
                    color: Colours.colours.onSurface
                    font: Tokens.font.title.large
                    elide: Text.ElideRight
                }

                Text {
                    Layout.fillWidth: true
                    text: win.page === "sensor" ? "Чувствительность, опрос и обработка движения PAW3950"
                          : win.page === "response" ? "Клик, питание и световой индикатор"
                          : "Назначение кнопок, паспорт устройства и резервные копии"
                    color: Colours.colours.onSurfaceVariant
                    font: Tokens.font.body.small
                    elide: Text.ElideRight
                }
            }

            Rectangle {
                implicitWidth: pill.implicitWidth + Tokens.padding.medium * 2
                implicitHeight: pill.implicitHeight + Tokens.padding.small * 2
                radius: Tokens.rounding.full
                color: Colours.layer(Colours.colours.surfaceContainerHigh, 1)

                RowLayout {
                    id: pill

                    anchors.centerIn: parent
                    spacing: Tokens.spacing.extraSmall

                    Rectangle {
                        Layout.alignment: Qt.AlignVCenter
                        implicitWidth: Tokens.padding.extraSmall
                        implicitHeight: implicitWidth
                        radius: Tokens.rounding.full
                        color: !AppState.live ? Colours.colours.error : (AppState.status.wired ? Colours.colours.primary : Colours.colours.tertiary)
                    }

                    Text {
                        Layout.alignment: Qt.AlignVCenter
                        text: {
                            if (!AppState.live)
                                return AppState.loading ? "Опрос…" : "Нет связи";
                            const s = AppState.status;
                            return `${s.connection} · ${s.batteryPercent}%`;
                        }
                        color: Colours.colours.onSurfaceVariant
                        font: Tokens.font.label.medium
                    }
                }
            }
        }

        Rectangle {
            id: errorBanner

            Layout.fillWidth: true
            visible: AppState.error !== ""
            implicitHeight: errorRow.implicitHeight + Tokens.padding.medium * 2
            radius: Tokens.rounding.large
            color: Colours.layer(Colours.colours.errorContainer, 1)

            RowLayout {
                id: errorRow

                anchors.fill: parent
                anchors.leftMargin: Tokens.padding.large
                anchors.rightMargin: Tokens.padding.medium
                spacing: Tokens.spacing.medium

                CsIcon {
                    text: "error"
                    color: Colours.colours.onErrorContainer
                }

                Text {
                    Layout.fillWidth: true
                    text: AppState.error
                    color: Colours.colours.onErrorContainer
                    font: Tokens.font.body.medium
                    wrapMode: Text.Wrap
                }

                CsButton {
                    text: "Повторить"
                    tonal: true
                    onClicked: AppState.refresh()
                }
            }
        }

        Loader {
            id: pageLoader

            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            sourceComponent: win.page === "sensor" ? sensorPage : win.page === "response" ? responsePage : buttonsPage
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.maximumWidth: win.contentMax
            Layout.alignment: Qt.AlignHCenter
            spacing: Tokens.spacing.medium

            Text {
                Layout.fillWidth: true
                text: AppState.notice
                color: Colours.colours.primary
                font: Tokens.font.label.medium
                elide: Text.ElideRight
            }

            CsButton {
                text: "Сбросить"
                enabled: AppState.live && AppState.modified && !AppState.busy
                onClicked: AppState.reset()
            }

            CsButton {
                text: AppState.busy ? "Применение…" : "Применить"
                icon: "save"
                primary: true
                enabled: AppState.live && AppState.modified && !AppState.busy
                onClicked: AppState.apply()
            }
        }
    }

    Component {
        id: sensorPage
        PageSensor {}
    }

    Component {
        id: responsePage
        PageResponse {}
    }

    Component {
        id: buttonsPage
        PageButtons {}
    }
}
