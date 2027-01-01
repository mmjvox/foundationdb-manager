import QtQuick
import QtQuick.Controls

Rectangle {
    id: badge

    property string text: ""
    property string tone: "neutral" // "neutral", "blue", "green", "amber", "red", "purple"

    implicitHeight: 20
    implicitWidth: lbl.implicitWidth + 12
    radius: 4

    color: {
        if (tone === "blue") return Theme.blueBg
        if (tone === "green") return Theme.greenBg
        if (tone === "amber") return Theme.warnBg
        if (tone === "red") return Theme.dangerBg
        if (tone === "purple") return Theme.purpleBg
        return Theme.border
    }

    border.width: 1
    border.color: {
        if (tone === "blue") return Theme.accent
        if (tone === "green") return Theme.greenBorder
        if (tone === "amber") return "#d97706"
        if (tone === "red") return "#dc2626"
        if (tone === "purple") return Theme.purpleBorder
        return Theme.border
    }

    Label {
        id: lbl
        anchors.centerIn: parent
        text: badge.text
        font.pixelSize: 10
        font.weight: Font.Medium
        color: {
            if (tone === "blue") return Theme.blueText
            if (tone === "green") return Theme.greenText
            if (tone === "amber") return Theme.warnText
            if (tone === "red") return Theme.dangerText
            if (tone === "purple") return Theme.purpleText
            return Theme.textDim
        }
    }
}
