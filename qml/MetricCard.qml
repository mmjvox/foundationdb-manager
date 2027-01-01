import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Rectangle {
    id: card

    property string title: ""
    property string value: "-"
    property string subtitle: ""
    property color accentColor: "#161616"

    implicitHeight: 92
    radius: 8
    color: "#ffffff"
    border.width: 1
    border.color: "#eceeef"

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
            color: "#6b7076"
            font.pixelSize: 11
            font.weight: Font.Medium
            Layout.fillWidth: true
            elide: Text.ElideRight
        }

        Label {
            text: card.value
            color: "#0b0b0c"
            font.pixelSize: 17
            font.weight: Font.Bold
            Layout.fillWidth: true
            elide: Text.ElideRight
        }

        Label {
            visible: card.subtitle.length > 0
            text: card.subtitle
            color: "#9a9fa6"
            font.pixelSize: 11
            Layout.fillWidth: true
            elide: Text.ElideRight
        }
    }
}
