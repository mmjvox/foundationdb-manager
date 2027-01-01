import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Button {
    id: control

    property string variant: "secondary" // "primary", "secondary", "danger", "warning", "ghost"
    property bool compact: false
    property string tooltipText: ""
    property string badgeText: ""

    implicitHeight: compact ? 24 : 28
    implicitWidth: Math.max(compact ? 56 : 72, contentRow.implicitWidth + (compact ? 16 : 20))
    hoverEnabled: true

    readonly property color bgNormal: {
        if (variant === "primary") return "#3574f0"
        if (variant === "danger") return "#ffffff"
        if (variant === "warning") return "#ffffff"
        if (variant === "ghost") return "transparent"
        return "#ffffff"
    }

    readonly property color bgHover: {
        if (variant === "primary") return "#366fe3"
        if (variant === "danger") return "#fdeeee"
        if (variant === "warning") return "#fff5e3"
        if (variant === "ghost") return "#ebecf0"
        return "#f7f8fa"
    }

    readonly property color bgPressed: {
        if (variant === "primary") return "#2f63c9"
        if (variant === "danger") return "#fadada"
        if (variant === "warning") return "#fbe9c6"
        return "#ebecf0"
    }

    readonly property color borderCol: {
        if (variant === "primary") return "#3574f0"
        if (variant === "danger") return "#e55765"
        if (variant === "warning") return "#e0a030"
        if (variant === "ghost") return "transparent"
        return "#c9ccd6"
    }

    readonly property color fgCol: {
        if (variant === "primary") return "#ffffff"
        if (variant === "danger") return "#c7222d"
        if (variant === "warning") return "#9e6a03"
        return "#27282c"
    }

    opacity: enabled ? 1.0 : 0.42

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.NoButton
        cursorShape: control.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
    }

    ToolTip.visible: hovered && tooltipText.length > 0
    ToolTip.delay: 450
    ToolTip.text: tooltipText

    contentItem: RowLayout {
        id: contentRow
        spacing: 6

        Item { Layout.fillWidth: true }

        Label {
            text: control.text
            color: control.fgCol
            font.pixelSize: 12
            font.weight: Font.Normal
            verticalAlignment: Text.AlignVCenter
        }

        Rectangle {
            visible: control.badgeText.length > 0
            implicitHeight: 16
            implicitWidth: Math.max(16, badgeLbl.implicitWidth + 8)
            radius: 8
            color: control.variant === "primary" ? "#2f63c9" : "#3574f0"

            Label {
                id: badgeLbl
                anchors.centerIn: parent
                text: control.badgeText
                color: "#ffffff"
                font.pixelSize: 10
                font.bold: true
            }
        }

        Item { Layout.fillWidth: true }
    }

    background: Rectangle {
        radius: 6
        color: control.down ? control.bgPressed : (control.hovered ? control.bgHover : control.bgNormal)
        border.width: 1
        border.color: control.borderCol

        Behavior on color { ColorAnimation { duration: 110 } }
    }
}
