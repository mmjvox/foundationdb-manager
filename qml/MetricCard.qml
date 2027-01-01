import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Rectangle {
    id: card

    property string title: ""
    property string value: "-"
    property string subtitle: ""
    property color accentColor: Theme.text

    implicitHeight: 92
    radius: 8
    color: Theme.surface
    border.width: 1
    border.color: Theme.border

    CardShadow {}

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
            color: Theme.textDim
            font.pixelSize: 11
            font.weight: Font.Medium
            Layout.fillWidth: true
            elide: Text.ElideRight
        }

        Label {
            text: card.value
            color: Theme.text
            font.pixelSize: 17
            font.weight: Font.Bold
            Layout.fillWidth: true
            elide: Text.ElideRight
        }

        Label {
            visible: card.subtitle.length > 0
            text: card.subtitle
            color: Theme.textFaint
            font.pixelSize: 11
            Layout.fillWidth: true
            elide: Text.ElideRight
        }
    }
}
