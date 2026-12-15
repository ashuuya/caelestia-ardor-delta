// SPDX-License-Identifier: GPL-3.0-or-later
//
// One titled group of connected settings rows. Sections flow into two columns
// on wide windows through PageScroll's GridLayout.

import QtQuick
import QtQuick.Layouts
import Caelestia.Config

ColumnLayout {
    Layout.fillWidth: true
    Layout.preferredWidth: 1
    Layout.minimumWidth: 0
    Layout.alignment: Qt.AlignTop
    spacing: Tokens.spacing.extraSmall / 2
}
