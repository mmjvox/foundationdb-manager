import QtQuick
import QtQuick.Controls

SpinBox {
    id: control

    implicitHeight: 32
    implicitWidth: 120
    editable: true

    contentItem: TextInput {
        z: 2
        text: control.textFromValue(control.value, control.locale)
        font.pixelSize: 12
        font.family: "monospace"
        color: "#f1f5f9"
        selectionColor: "#2563eb"
        selectedTextColor: "#ffffff"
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
        color: control.up.pressed ? "#1d4ed8" : (control.up.hovered ? "#283347" : "transparent")

        Label {
            anchors.centerIn: parent
            text: "+"
            font.pixelSize: 13
            font.bold: true
            color: control.up.hovered ? "#f1f5f9" : "#94a3b8"
        }
    }

    down.indicator: Rectangle {
        x: control.mirrored ? parent.width - width : 0
        height: parent.height
        implicitWidth: 26
        radius: 5
        color: control.down.pressed ? "#1d4ed8" : (control.down.hovered ? "#283347" : "transparent")

        Label {
            anchors.centerIn: parent
            text: "−"
            font.pixelSize: 13
            font.bold: true
            color: control.down.hovered ? "#f1f5f9" : "#94a3b8"
        }
    }

    background: Rectangle {
        implicitWidth: 110
        radius: 6
        color: "#0f141d"
        border.width: 1
        border.color: control.activeFocus ? "#3b82f6" : "#252e3f"
    }
}
