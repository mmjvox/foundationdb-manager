import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

AbstractButton {
    id: control

    property color accentColor: "#3b82f6"
    property string tooltipText: ""

    checkable: true
    hoverEnabled: true
    implicitHeight: 28
    implicitWidth: row.implicitWidth + 4

    ToolTip.visible: hovered && tooltipText.length > 0
    ToolTip.delay: 450
    ToolTip.text: tooltipText

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.NoButton
        cursorShape: control.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
    }

    contentItem: RowLayout {
        id: row
        spacing: 7

        Rectangle {
            Layout.alignment: Qt.AlignVCenter
            width: 32
            height: 18
            radius: 9
            color: control.checked ? control.accentColor : "#1e2636"
            border.width: 1
            border.color: control.checked ? Qt.lighter(control.accentColor, 1.15) : (control.hovered ? "#3b4963" : "#2c364a")

            Behavior on color { ColorAnimation { duration: 130 } }

            Rectangle {
                width: 12
                height: 12
                radius: 6
                anchors.verticalCenter: parent.verticalCenter
                x: control.checked ? (parent.width - width - 3) : 3
                color: control.checked ? "#ffffff" : "#94a3b8"

                Behavior on x { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
            }
        }

        Label {
            Layout.alignment: Qt.AlignVCenter
            visible: control.text.length > 0
            text: control.text
            color: control.checked ? "#f1f5f9" : "#94a3b8"
            font.pixelSize: 12
            font.weight: control.checked ? Font.Medium : Font.Normal
            verticalAlignment: Text.AlignVCenter
        }
    }
}
