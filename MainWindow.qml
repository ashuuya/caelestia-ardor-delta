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
    function shortConnection(label) {
        const text = String(label || "");
        if (/usb/i.test(text))
            return "USB";
        return I18n.t(text.replace(/\s*\([^)]*\)/g, ""));
    }
    readonly property var statusText: {
        if (AppState.loading && !AppState.live)
            return I18n.t("Опрос…");
        if (AppState.asleep)
            return I18n.t("Сон 2.4G");
        if (!AppState.live)
            return I18n.t("Нет связи");
        const s = AppState.status;
        return `${win.shortConnection(s.connection)} · ${s.batteryPercent}%${s.batteryCharging ? " ⚡" : ""}`;
    }

    signal quitRequested()

    title: "Ardor Delta"
    Config.screen: win.screen ? win.screen.name : ""
    Tokens.screen: win.screen ? win.screen.name : ""
    readonly property int naturalHeight: Math.round((win.screen ? win.screen.height : 1440) * Tokens.sizes.nexus.heightMult)
    readonly property int naturalWidth: Math.round(win.naturalHeight * Tokens.sizes.nexus.ratio)
    implicitWidth: win.naturalWidth
    implicitHeight: win.naturalHeight
    minimumSize: Qt.size(800, 500)
    color: {
        if (!Colours.ready)
            return "transparent";
        const surface = Colours.layer(Colours.colours.surface, 0);
        // Like a terminal app: fullscreen drops the translucent shell alpha.
        return win.fullscreen ? Qt.alpha(surface, 1) : surface;
    }
    surfaceFormat.opaque: false
    visible: true

    function showWindow(): void {
        const wasHidden = !win.visible;
        win.visible = true;
        if (wasHidden)
            AppState.refresh(true);
    }

    function hideWindow(): void {
        win.visible = false;
    }

    function toggleWindow(): void {
        if (win.visible)
            win.hideWindow();
        else
            win.showWindow();
    }

    onVisibleChanged: AppState.windowVisible = win.visible
    Component.onCompleted: AppState.windowVisible = win.visible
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
        activeFocusOnTab: true
        Accessible.role: Accessible.Button
        Accessible.name: I18n.t("Закрыть окно")
        Accessible.onPressAction: win.hideWindow()
        Keys.onPressed: event => {
            if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
                win.hideWindow();
                event.accepted = true;
            }
        }

        Rectangle {
            anchors.fill: parent
            radius: Tokens.rounding.full
            color: "transparent"
            border.width: closeButton.activeFocus ? 2 : 0
            border.color: Colours.colours.primary
            z: 10
        }

        Behavior on scale {
            NumberAnimation {
                duration: Tokens.anim.durations.expressiveFastEffects
                easing: Tokens.anim.standard
            }
        }

        CsStateLayer {
            id: closeLayer

            anchors.fill: parent
            radius: Tokens.rounding.full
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
            z: 20

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0

                Text {
                    Layout.fillWidth: true
                    text: win.page === "sensor" ? I18n.t("Сенсор") : win.page === "response" ? I18n.t("Отклик") : win.page === "buttons" ? I18n.t("Кнопки") : I18n.t("Настройки")
                    color: Colours.colours.onSurface
                    font: Tokens.font.title.large
                    elide: Text.ElideRight
                }

                Text {
                    Layout.fillWidth: true
                    text: win.page === "sensor" ? I18n.t("Чувствительность, опрос и обработка движения PAW3950")
                          : win.page === "response" ? I18n.t("Клик, питание и световой индикатор")
                          : win.page === "buttons" ? I18n.t("Назначение кнопок мыши")
                          : I18n.t("Язык интерфейса, паспорт устройства и резервные копии")
                    color: Colours.colours.onSurfaceVariant
                    font: Tokens.font.body.small
                    elide: Text.ElideRight
                }
            }

            Item {
                implicitWidth: pillRow.implicitWidth + Tokens.padding.medium * 2
                implicitHeight: pillRow.implicitHeight + Tokens.padding.small * 2

                Rectangle {
                    anchors.fill: parent
                    radius: Tokens.rounding.full
                    color: Colours.layer(Colours.colours.surfaceContainerHigh, 1)
                }

                RowLayout {
                    id: pillRow

                    anchors.centerIn: parent
                    spacing: Tokens.spacing.extraSmall

                    Rectangle {
                        Layout.alignment: Qt.AlignVCenter
                        implicitWidth: Tokens.padding.extraSmall
                        implicitHeight: implicitWidth
                        radius: Tokens.rounding.full
                        color: AppState.asleep ? Colours.colours.tertiary
                             : !AppState.live ? Colours.colours.error
                             : (AppState.status.wired ? Colours.colours.primary : Colours.colours.tertiary)
                    }

                    Text {
                        Layout.alignment: Qt.AlignVCenter
                        text: win.statusText
                        color: AppState.asleep || !AppState.live ? Colours.colours.error : Colours.colours.onSurfaceVariant
                        font: Tokens.font.label.medium
                    }
                }

                MouseArea {
                    id: pillHover

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                }

                Rectangle {
                    visible: pillHover.containsMouse && AppState.live
                    z: 50
                    anchors.right: parent.right
                    anchors.top: parent.bottom
                    anchors.topMargin: Tokens.spacing.small
                    implicitWidth: details.implicitWidth + Tokens.padding.medium * 2
                    implicitHeight: details.implicitHeight + Tokens.padding.medium * 2
                    radius: Tokens.rounding.medium
                    color: Colours.colours.surfaceContainerHighest
                    border.width: 1
                    border.color: Colours.colours.outlineVariant

                    Text {
                        id: details

                        anchors.centerIn: parent
                        text: {
                            const s = AppState.status;
                            if (!AppState.live || !s.hidrawPath)
                                return "";
                            const active = (s.dpiStages || [])[s.currentDpiStage || 0] || 0;
                            const pid = "3554:" + Number(s.usbPid).toString(16).padStart(4, "0");
                            return [
                                I18n.t("Заряд: ") + `${s.batteryPercent}% · ${s.batteryMv} ${I18n.t("мВ")}` + (s.batteryCharging ? " · " + I18n.t("зарядка") : ""),
                                I18n.t(" · Канал: ") + `${I18n.t(s.connection)} · ${active} DPI · ${s.reportRate} ${I18n.t("Гц")}`,
                                I18n.t("Прошивка:") + " " + s.firmware,
                                I18n.t("Узел:") + " " + s.hidrawPath + " · PID " + pid
                            ].join("\n");
                        }
                        color: Colours.colours.onSurface
                        font: Tokens.font.label.small
                        lineHeight: 1.2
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
                    text: AppState.asleep ? "bedtime" : "error"
                    color: Colours.colours.onErrorContainer
                }

                Text {
                    Layout.fillWidth: true
                    text: I18n.t(AppState.error)
                    color: Colours.colours.onErrorContainer
                    font: Tokens.font.body.medium
                    wrapMode: Text.Wrap
                }

                CsButton {
                    text: I18n.t("Повторить")
                    tonal: true
                    visible: !AppState.asleep
                    onClicked: AppState.refresh()
                }
            }
        }

        Loader {
            id: pageLoader

            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            sourceComponent: win.page === "sensor" ? sensorPage : win.page === "response" ? responsePage : win.page === "buttons" ? buttonsPage : settingsPage
        }

        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: Tokens.padding.extraLarge

            RowLayout {
                anchors.centerIn: parent
                spacing: Tokens.spacing.small
                visible: AppState.busy || (AppState.loading && !AppState.live)

                CsLoadingIndicator {
                    implicitSize: Tokens.font.body.medium.pointSize + Tokens.padding.small
                    color: Colours.colours.primary
                }

                Text {
                    text: I18n.t("Синхронизация…")
                    color: Colours.colours.onSurfaceVariant
                    font: Tokens.font.label.medium
                }
            }
        }
    }

    Rectangle {
        id: toast

        readonly property bool shown: AppState.toastText !== ""
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Tokens.padding.extraLarge
        width: Math.min(parent.width - Tokens.padding.extraLarge * 2, toastText.implicitWidth + Tokens.padding.large * 2)
        implicitHeight: toastText.implicitHeight + Tokens.padding.medium * 2
        radius: Tokens.rounding.medium
        color: AppState.toastError ? Colours.colours.errorContainer : Colours.colours.inverseSurface
        visible: opacity > 0
        opacity: shown ? 1 : 0
        z: 200

        Behavior on opacity {
            NumberAnimation {
                duration: Tokens.anim.durations.normal
                easing: Tokens.anim.standard
            }
        }

        Text {
            id: toastText
            anchors.centerIn: parent
            width: Math.min(implicitWidth, toast.width - Tokens.padding.large * 2)
            text: I18n.t(AppState.toastText)
            color: AppState.toastError ? Colours.colours.onErrorContainer : Colours.colours.inverseOnSurface
            font: Tokens.font.body.medium
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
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
        id: settingsPage

        PageSettings {}
    }

    Component {
        id: buttonsPage
        PageButtons {}
    }
}
