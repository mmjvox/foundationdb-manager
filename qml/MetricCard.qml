import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Rectangle {
    id: card

    property string title: ""
    property string value: "-"
    property string subtitle: ""
    property color accentColor: "#3b82f6"

    implicitHeight: 84
    radius: 8
    color: "#171d29"
    border.width: 1
    border.color: "#252e3f"

    Rectangle {
        width: 3
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.topMargin: 10
        anchors.bottomMargin: 10
        radius: 2
        color: card.accentColor
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.leftMargin: 14
        anchors.rightMargin: 12
        anchors.topMargin: 10
        anchors.bottomMargin: 10
        spacing: 4

        Label {
            text: card.title
            color: "#94a3b8"
            font.pixelSize: 11
            font.weight: Font.Medium
            Layout.fillWidth: true
            elide: Text.ElideRight
        }

        Label {
            text: card.value
            color: "#f1f5f9"
            font.pixelSize: 17
            font.weight: Font.Bold
            Layout.fillWidth: true
            elide: Text.ElideRight
        }

        Label {
            visible: card.subtitle.length > 0
            text: card.subtitle
            color: "#64748b"
            font.pixelSize: 11
            Layout.fillWidth: true
            elide: Text.ElideRight
        }
    }
}
