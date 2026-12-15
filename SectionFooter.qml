// SPDX-License-Identifier: GPL-3.0-or-later
//
// Per-section reset/apply pair, like the original app. The apply label carries
// the number of flash writes the daemon would perform for this section.

import QtQuick
import QtQuick.Layouts
import Caelestia.Config

RowLayout {
    id: root

    property string section: ""
    readonly property int dirty: AppState.dirtyCount(root.section)

    Layout.fillWidth: true
    Layout.topMargin: Tokens.spacing.small
    spacing: Tokens.spacing.small

    Item { Layout.fillWidth: true }

    CsButton {
        text: I18n.t("Сбросить")
        enabled: root.dirty > 0 && !AppState.busy
        onClicked: AppState.resetSection(root.section)
    }

    CsButton {
        text: I18n.t("Применить") + (root.dirty > 0 ? ` (${root.dirty})` : "")
        icon: "save"
        primary: true
        enabled: root.dirty > 0 && !AppState.busy
        onClicked: AppState.applySection(root.section)
    }
}
