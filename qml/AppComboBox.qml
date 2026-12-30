import QtQuick
import QtQuick.Controls

ComboBox {
    id: control

    implicitHeight: 32
    implicitWidth: 140
    hoverEnabled: true

    delegate: ItemDelegate {
        width: control.width
        height: 30
        highlighted: control.highlightedIndex === index

        contentItem: Label {
            text: modelData
            color: highlighted ? "#ffffff" : "#e2e8f0"
            font.pixelSize: 12
            font.family: "monospace"
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
        }

        background: Rectangle {
            color: highlighted ? "#2563eb" : "transparent"
            radius: 4
        }
    }

    indicator: Label {
        x: control.width - width - 10
        y: (control.availableHeight - height) / 2
        text: "▾"
        color: "#94a3b8"
        font.pixelSize: 11
    }

    contentItem: Label {
        leftPadding: 10
        rightPadding: 26
        text: control.displayText
        font.pixelSize: 12
        font.family: "monospace"
        color: "#f1f5f9"
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
    }

    background: Rectangle {
        radius: 6
        color: control.hovered ? "#171f2e" : "#0f141d"
        border.width: 1
        border.color: control.visualFocus || control.popup.visible ? "#3b82f6" : (control.hovered ? "#3b4963" : "#252e3f")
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
            color: "#171d29"
            border.color: "#2c364a"
            border.width: 1
            radius: 6
        }
    }
}
