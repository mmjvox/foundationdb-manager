import QtQuick
import QtQuick.Controls

ComboBox {
    id: control

    implicitHeight: 28
    implicitWidth: 140
    hoverEnabled: true

    delegate: ItemDelegate {
        width: control.width
        height: 30
        highlighted: control.highlightedIndex === index

        contentItem: Label {
            text: modelData
            color: highlighted ? "#ffffff" : "#1b1c1e"
            font.pixelSize: 12
            font.family: "monospace"
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
        }

        background: Rectangle {
            color: highlighted ? "#3574f0" : "transparent"
            radius: 4
        }
    }

    indicator: Label {
        x: control.width - width - 10
        y: (control.availableHeight - height) / 2
        text: "▾"
        color: "#6b7076"
        font.pixelSize: 11
    }

    contentItem: Label {
        leftPadding: 8
        rightPadding: 26
        text: control.displayText
        font.pixelSize: 12
        font.family: "monospace"
        color: "#27282c"
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
    }

    background: Rectangle {
        radius: 6
        color: control.hovered ? "#f7f8fa" : "#ffffff"
        border.width: 1
        border.color: control.visualFocus || control.popup.visible ? "#3574f0" : (control.hovered ? "#a9adb8" : "#c9ccd6")
    }

    popup: Popup {
        y: control.height + 4
        width: control.width
        implicitHeight: contentItem.implicitHeight + 8
        padding: 4

        contentItem: ListView {
            clip: true
            implicitHeight: contentHeight
            model: control.popup.visible ? control.delegateModel : null
            currentIndex: control.highlightedIndex
            ScrollIndicator.vertical: ScrollIndicator {}
        }

        background: Rectangle {
            color: "#ffffff"
            border.color: "#dfe1e5"
            border.width: 1
            radius: 8
        }
    }
}
