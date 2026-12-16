// SPDX-License-Identifier: GPL-3.0-or-later
//
// DPI stage colour picker: palette swatches plus an exact #RRGGBB field.

import QtQuick
pragma ComponentBehavior: Bound
import QtQuick.Layouts
import Caelestia.Config

CsDialog {
    id: root

    property int colour: 0xFFFFFF
    property string hex: "#FFFFFF"
    signal picked(int value)

    title: I18n.t("Цвет индикатора ступени DPI")

    onOpenChanged: {
        if (root.open) {
            root.colour = root.colour & 0xFFFFFF;
            root.hex = "#" + root.colour.toString(16).padStart(6, "0").toUpperCase();
        }
    }

    function commitHex(text) {
        const m = /^#?([0-9a-fA-F]{6})$/.exec(String(text).trim());
        if (!m)
            return false;
        const v = parseInt(m[1], 16);
        root.colour = v;
        root.hex = "#" + m[1].toUpperCase();
        return true;
    }

    Rectangle {
        Layout.fillWidth: true
        implicitHeight: Tokens.padding.extraLarge * 2
        radius: Tokens.rounding.medium
        color: "#" + root.colour.toString(16).padStart(6, "0")
    }

    GridLayout {
        Layout.fillWidth: true
        columns: 8
        columnSpacing: Tokens.spacing.small
        rowSpacing: Tokens.spacing.small

        Repeater {
            model: [0xFF0000, 0xFF5722, 0xFFC107, 0xFFEB3B, 0x4CAF50, 0x00BCD4, 0x2196F3, 0x3F51B5,
                    0x9C27B0, 0xE91E63, 0xFFFFFF, 0x9E9E9E, 0x607D8B, 0x000000, 0x00E676, 0xFF4081]

            delegate: Rectangle {
                id: swatch

                required property int modelData
                readonly property bool current: (root.colour & 0xFFFFFF) === modelData

                Layout.preferredWidth: Tokens.font.body.medium.pointSize * 1.7
                Layout.preferredHeight: Layout.preferredWidth
                radius: Tokens.rounding.full
                color: "#" + modelData.toString(16).padStart(6, "0")
                border.width: current ? 3 : 1
                border.color: current ? Colours.colours.primary : Colours.colours.outline

                CsStateLayer {
                    anchors.fill: parent
                    radius: parent.radius
                    onClicked: {
                        root.colour = swatch.modelData;
                        root.hex = "#" + swatch.modelData.toString(16).padStart(6, "0").toUpperCase();
                    }
                }
            }
        }
    }

    CsTextField {
        Layout.fillWidth: true
        placeholder: "#RRGGBB"
        text: root.hex
        onEdited: root.hex = text.toUpperCase()
        onAccepted: {
            if (!root.commitHex(text))
                root.hex = "#" + root.colour.toString(16).padStart(6, "0").toUpperCase();
            else
                root.hex = "#" + root.colour.toString(16).padStart(6, "0").toUpperCase();
        }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: Tokens.spacing.small

        Item { Layout.fillWidth: true }

        CsButton {
            text: I18n.t("Отмена")
            onClicked: root.closed()
        }

        CsButton {
            text: I18n.t("Выбрать")
            primary: true
            onClicked: {
                if (root.commitHex(root.hex)) {
                    root.picked(root.colour & 0xFFFFFF);
                    root.closed();
                }
            }
        }
    }
}
