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
            color: highlighted ? "#ffffff" : Theme.text
            font.pixelSize: 12
            font.family: "monospace"
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
        }

        background: Rectangle {
            color: highlighted ? Theme.accent : "transparent"
            radius: 4
        }
    }

    indicator: Label {
        x: control.width - width - 10
        y: (control.availableHeight - height) / 2
        text: "▾"
        color: Theme.textDim
        font.pixelSize: 11
    }

    contentItem: Label {
        leftPadding: 8
        rightPadding: 26
        text: control.displayText
        font.pixelSize: 12
        font.family: "monospace"
        color: Theme.text
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
    }

    background: Rectangle {
        radius: 6
        color: control.hovered ? Theme.surfaceAlt : Theme.surface
        border.width: 1
        border.color: control.visualFocus || control.popup.visible ? Theme.accent : (control.hovered ? Theme.borderHover : Theme.borderStrong)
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
            color: Theme.surface
            border.color: Theme.border
            border.width: 1
            radius: 8
        }
    }
}
