import QtQuick
import QtQuick.Controls

TextField {
    id: control

    property bool monospace: false
    property bool clearable: false

    implicitHeight: 28
    color: Theme.text
    placeholderTextColor: Theme.textFaint
    selectionColor: Theme.selection
    selectedTextColor: Theme.text
    font.pixelSize: 12
    font.family: monospace ? "monospace" : ""
    leftPadding: 8
    rightPadding: (clearable && text.length > 0) ? 28 : 10
    verticalAlignment: TextInput.AlignVCenter

    background: Rectangle {
        radius: 6
        color: control.enabled ? Theme.surface : Theme.surfaceAlt
        border.width: control.activeFocus ? 2 : 1
        border.color: control.activeFocus ? Theme.accent : (control.hovered ? Theme.borderHover : Theme.borderStrong)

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
        color: clearMouse.containsMouse ? Theme.border : "transparent"

        Label {
            anchors.centerIn: parent
            text: "✕"
            color: clearMouse.containsMouse ? Theme.text : Theme.textFaint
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
