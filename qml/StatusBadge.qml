import QtQuick
import QtQuick.Controls

Rectangle {
    id: badge

    property string text: ""
    property string tone: "neutral" // "neutral", "blue", "green", "amber", "red", "purple"

    implicitHeight: 18
    implicitWidth: lbl.implicitWidth + 12
    radius: 4

    color: {
        if (tone === "blue") return "#172554"
        if (tone === "green") return "#062e22"
        if (tone === "amber") return "#332209"
        if (tone === "red") return "#36131a"
        if (tone === "purple") return "#291745"
        return "#1e2636"
    }

    border.width: 1
    border.color: {
        if (tone === "blue") return "#1e40af"
        if (tone === "green") return "#059669"
        if (tone === "amber") return "#d97706"
        if (tone === "red") return "#dc2626"
        if (tone === "purple") return "#7c3aed"
        return "#2c364a"
    }

    Label {
        id: lbl
        anchors.centerIn: parent
        text: badge.text
        font.pixelSize: 10
        font.weight: Font.Bold
        color: {
            if (tone === "blue") return "#93c5fd"
            if (tone === "green") return "#6ee7b7"
            if (tone === "amber") return "#fcd34d"
            if (tone === "red") return "#fca5a5"
            if (tone === "purple") return "#d8b4fe"
            return "#94a3b8"
        }
    }
}
