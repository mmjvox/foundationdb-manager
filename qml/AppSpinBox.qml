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
        color: "#27282c"
        selectionColor: "#a6c5ff"
        selectedTextColor: "#000000"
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
        color: control.up.pressed ? "#d5dffb" : (control.up.hovered ? "#ebecf0" : "transparent")

        Label {
            anchors.centerIn: parent
            text: "+"
            font.pixelSize: 13
            font.bold: true
            color: control.up.hovered ? "#0b0b0c" : "#6b7076"
        }
    }

    down.indicator: Rectangle {
        x: control.mirrored ? parent.width - width : 0
        height: parent.height
        implicitWidth: 26
        radius: 5
        color: control.down.pressed ? "#d5dffb" : (control.down.hovered ? "#ebecf0" : "transparent")

        Label {
            anchors.centerIn: parent
            text: "−"
            font.pixelSize: 13
            font.bold: true
            color: control.down.hovered ? "#0b0b0c" : "#6b7076"
        }
    }

    background: Rectangle {
        implicitWidth: 110
        radius: 6
        color: "#ffffff"
        border.width: 1
        border.color: control.activeFocus ? "#3574f0" : "#c9ccd6"
    }
}
