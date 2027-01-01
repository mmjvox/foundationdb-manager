import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

AbstractButton {
    id: control

    property color accentColor: Theme.accent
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
            width: 28
            height: 16
            radius: 8
            color: control.checked ? control.accentColor : Theme.surface
            border.width: 1
            border.color: control.checked ? control.accentColor : (control.hovered ? Theme.borderHover : Theme.borderStrong)

            Behavior on color { ColorAnimation { duration: 130 } }

            Rectangle {
                width: 10
                height: 10
                radius: 5
                anchors.verticalCenter: parent.verticalCenter
                x: control.checked ? (parent.width - width - 3) : 3
                color: control.checked ? "#ffffff" : Theme.textFaint

                Behavior on x { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
            }
        }

        Label {
            Layout.alignment: Qt.AlignVCenter
            visible: control.text.length > 0
            text: control.text
            color: Theme.text
            font.pixelSize: 12
            font.weight: Font.Normal
            verticalAlignment: Text.AlignVCenter
        }
    }
}
