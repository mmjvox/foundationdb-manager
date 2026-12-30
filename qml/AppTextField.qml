import QtQuick
import QtQuick.Controls

TextField {
    id: control

    property bool monospace: false
    property bool clearable: false

    implicitHeight: 32
    color: "#f1f5f9"
    placeholderTextColor: "#64748b"
    selectionColor: "#2563eb"
    selectedTextColor: "#ffffff"
    font.pixelSize: 12
    font.family: monospace ? "monospace" : ""
    leftPadding: 10
    rightPadding: (clearable && text.length > 0) ? 28 : 10
    verticalAlignment: TextInput.AlignVCenter

    background: Rectangle {
        radius: 6
        color: control.enabled ? "#0f141d" : "#131822"
        border.width: 1
        border.color: control.activeFocus ? "#3b82f6" : (control.hovered ? "#334155" : "#252e3f")

        Behavior on border.color { ColorAnimation { duration: 120 } }
    }

    Rectangle {
        visible: control.clearable && control.text.length > 0 && control.enabled
        width: 18
        height: 18
        radius: 9
        anchors.right: parent.right
        anchors.rightMargin: 6
        anchors.verticalCenter: parent.verticalCenter
        color: clearMouse.containsMouse ? "#283347" : "transparent"

        Label {
            anchors.centerIn: parent
            text: "✕"
            color: clearMouse.containsMouse ? "#e2e8f0" : "#64748b"
            font.pixelSize: 10
        }

        MouseArea {
            id: clearMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                control.text = ""
                control.textEdited()
                control.accepted()
            }
        }
    }
}
