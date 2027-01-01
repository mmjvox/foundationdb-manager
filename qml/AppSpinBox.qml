import QtQuick
import QtQuick.Controls

SpinBox {
    id: control

    implicitHeight: 28
    implicitWidth: 120
    editable: true

    contentItem: TextInput {
        z: 2
        text: control.textFromValue(control.value, control.locale)
        font.pixelSize: 12
        font.family: "monospace"
        color: Theme.text
        selectionColor: Theme.selection
        selectedTextColor: Theme.text
        horizontalAlignment: Qt.AlignHCenter
        verticalAlignment: Qt.AlignVCenter
        readOnly: !control.editable
        validator: control.validator
        inputMethodHints: Qt.ImhFormattedNumbersOnly
    }

    up.indicator: Rectangle {
        x: control.mirrored ? 0 : parent.width - width
        height: parent.height
        implicitWidth: 26
        radius: 5
        color: control.up.pressed ? Theme.accentSoft : (control.up.hovered ? Theme.hover : "transparent")

        Label {
            anchors.centerIn: parent
            text: "+"
            font.pixelSize: 13
            font.bold: true
            color: control.up.hovered ? Theme.text : Theme.textDim
        }
    }

    down.indicator: Rectangle {
        x: control.mirrored ? parent.width - width : 0
        height: parent.height
        implicitWidth: 26
        radius: 5
        color: control.down.pressed ? Theme.accentSoft : (control.down.hovered ? Theme.hover : "transparent")

        Label {
            anchors.centerIn: parent
            text: "−"
            font.pixelSize: 13
            font.bold: true
            color: control.down.hovered ? Theme.text : Theme.textDim
        }
    }

    background: Rectangle {
        implicitWidth: 110
        radius: 6
        color: Theme.surface
        border.width: 1
        border.color: control.activeFocus ? Theme.accent : Theme.borderStrong
    }
}
