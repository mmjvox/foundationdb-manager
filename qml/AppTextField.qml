import QtQuick
import QtQuick.Controls

TextField {
    id: control

    property bool monospace: false
    property bool clearable: false

    implicitHeight: 28
    color: "#27282c"
    placeholderTextColor: "#868a91"
    selectionColor: "#a6c5ff"
    selectedTextColor: "#000000"
    font.pixelSize: 12
    font.family: monospace ? "monospace" : ""
    leftPadding: 8
    rightPadding: (clearable && text.length > 0) ? 28 : 10
    verticalAlignment: TextInput.AlignVCenter

    background: Rectangle {
        radius: 6
        color: control.enabled ? "#ffffff" : "#f7f8fa"
        border.width: control.activeFocus ? 2 : 1
        border.color: control.activeFocus ? "#3574f0" : (control.hovered ? "#a9adb8" : "#c9ccd6")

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
        color: clearMouse.containsMouse ? "#eceeef" : "transparent"

        Label {
            anchors.centerIn: parent
            text: "✕"
            color: clearMouse.containsMouse ? "#1b1c1e" : "#9a9fa6"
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
