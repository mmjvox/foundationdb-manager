import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Button {
    id: control

    property string variant: "secondary" // "primary", "secondary", "danger", "warning", "ghost"
    property bool compact: false
    property string tooltipText: ""
    property string badgeText: ""

    implicitHeight: compact ? 26 : 32
    implicitWidth: Math.max(compact ? 56 : 72, contentRow.implicitWidth + (compact ? 18 : 24))
    hoverEnabled: true

    readonly property color bgNormal: {
        if (variant === "primary") return "#2563eb"
        if (variant === "danger") return "#2b161b"
        if (variant === "warning") return "#2d2210"
        if (variant === "ghost") return "transparent"
        return "#1e2636"
    }

    readonly property color bgHover: {
        if (variant === "primary") return "#3b82f6"
        if (variant === "danger") return "#dc2626"
        if (variant === "warning") return "#d97706"
        if (variant === "ghost") return "#1e2636"
        return "#283347"
    }

    readonly property color bgPressed: {
        if (variant === "primary") return "#1d4ed8"
        if (variant === "danger") return "#b91c1c"
        if (variant === "warning") return "#b45309"
        return "#171e2b"
    }

    readonly property color borderCol: {
        if (variant === "primary") return "#3b82f6"
        if (variant === "danger") return control.hovered ? "#ef4444" : "#5c242e"
        if (variant === "warning") return control.hovered ? "#f59e0b" : "#5c4318"
        if (variant === "ghost") return control.hovered ? "#2c374d" : "transparent"
        return control.hovered ? "#3b4963" : "#2c364a"
    }

    readonly property color fgCol: {
        if (variant === "primary") return "#ffffff"
        if (variant === "danger") return control.hovered ? "#ffffff" : "#fca5a5"
        if (variant === "warning") return control.hovered ? "#ffffff" : "#fcd34d"
        return "#e2e8f0"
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
            font.pixelSize: control.compact ? 11 : 12
            font.weight: control.variant === "primary" ? Font.DemiBold : Font.Medium
            verticalAlignment: Text.AlignVCenter
        }

        Rectangle {
            visible: control.badgeText.length > 0
            implicitHeight: 16
            implicitWidth: Math.max(16, badgeLbl.implicitWidth + 8)
            radius: 8
            color: control.variant === "primary" ? "#1e40af" : "#3b82f6"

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
