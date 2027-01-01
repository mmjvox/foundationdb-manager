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
    padding: 0
    topPadding: 0
    bottomPadding: 0
    leftPadding: 0
    rightPadding: 0

    readonly property color bgNormal: {
        if (variant === "primary") return Theme.accent
        if (variant === "danger") return Theme.surface
        if (variant === "warning") return Theme.surface
        if (variant === "ghost") return "transparent"
        return Theme.surface
    }

    readonly property color bgHover: {
        if (variant === "primary") return "#366fe3"
        if (variant === "danger") return Theme.dangerBg
        if (variant === "warning") return Theme.warnBg
        if (variant === "ghost") return Theme.hover
        return Theme.surfaceAlt
    }

    readonly property color bgPressed: {
        if (variant === "primary") return "#2f63c9"
        if (variant === "danger") return Theme.dangerPressed
        if (variant === "warning") return Theme.warnPressed
        return Theme.hover
    }

    readonly property color borderCol: {
        if (variant === "primary") return Theme.accent
        if (variant === "danger") return "#e55765"
        if (variant === "warning") return "#e0a030"
        if (variant === "ghost") return "transparent"
        return Theme.borderStrong
    }

    readonly property color fgCol: {
        if (!control.enabled && variant !== "primary") return Theme.textFaint
        if (variant === "primary") return "#ffffff"
        if (variant === "danger") return Theme.dangerText
        if (variant === "warning") return Theme.warnText
        return Theme.text
    }

    opacity: enabled ? 1.0 : (variant === "primary" ? 0.5 : 0.8)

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
            Layout.alignment: Qt.AlignVCenter
            text: control.text
            horizontalAlignment: Text.AlignHCenter
            topPadding: 0
            bottomPadding: 0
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
            color: control.variant === "primary" ? "#2f63c9" : Theme.accent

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
