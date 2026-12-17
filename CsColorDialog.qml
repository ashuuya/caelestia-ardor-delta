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
    readonly property var paletteColours: [0xFF0000, 0xFF5722, 0xFFC107, 0xFFEB3B, 0x4CAF50, 0x00BCD4, 0x2196F3, 0x3F51B5,
        0x9C27B0, 0xE91E63, 0xFFFFFF, 0x9E9E9E, 0x607D8B, 0x000000, 0x00E676, 0xFF4081]

    title: I18n.t("Цвет индикатора ступени DPI")

    onOpenChanged: {
        if (root.open) {
            root.colour = root.colour & 0xFFFFFF;
            root.hex = "#" + root.colour.toString(16).padStart(6, "0").toUpperCase();
            root.prepareOpen();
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
            model: root.paletteColours

            delegate: Rectangle {
                id: swatch

                required property int index
                required property int modelData
                readonly property bool current: (root.colour & 0xFFFFFF) === modelData

                function selectColour(): void {
                    root.colour = swatch.modelData;
                    root.hex = "#" + swatch.modelData.toString(16).padStart(6, "0").toUpperCase();
                }

                Layout.preferredWidth: Tokens.font.body.medium.pointSize * 1.7
                Layout.preferredHeight: Layout.preferredWidth
                radius: Tokens.rounding.full
                color: "#" + modelData.toString(16).padStart(6, "0")
                border.width: (current ? 3 : 1) + (swatch.activeFocus ? 2 : 0)
                border.color: current || swatch.activeFocus ? Colours.colours.primary : Colours.colours.outline
                activeFocusOnTab: true
                Accessible.role: Accessible.RadioButton
                Accessible.name: "#" + modelData.toString(16).padStart(6, "0").toUpperCase()
                Accessible.checked: current
                Accessible.onPressAction: swatch.selectColour()

                Keys.onPressed: event => {
                    if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
                        swatch.selectColour();
                        event.accepted = true;
                    } else if (event.key === Qt.Key_Left || event.key === Qt.Key_Right
                               || event.key === Qt.Key_Up || event.key === Qt.Key_Down
                               || event.key === Qt.Key_Home || event.key === Qt.Key_End) {
                        const count = root.paletteColours.length;
                        let next = swatch.index;
                        if (event.key === Qt.Key_Left || event.key === Qt.Key_Up)
                            next = swatch.index - 1;
                        else if (event.key === Qt.Key_Right || event.key === Qt.Key_Down)
                            next = swatch.index + 1;
                        else if (event.key === Qt.Key_Home)
                            next = 0;
                        else if (event.key === Qt.Key_End)
                            next = count - 1;
                        if (next >= 0 && next < count && next !== swatch.index) {
                            const item = swatch.parent.children[next];
                            if (item)
                                item.forceActiveFocus();
                        }
                        event.accepted = true;
                    }
                }

                CsStateLayer {
                    anchors.fill: parent
                    radius: parent.radius
                    onClicked: swatch.selectColour()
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
