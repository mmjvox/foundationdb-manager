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
        if (tone === "blue") return "#e9efff"
        if (tone === "green") return "#e4f7ee"
        if (tone === "amber") return "#fff5e3"
        if (tone === "red") return "#fdeeee"
        if (tone === "purple") return "#f2eaff"
        return "#eff0f1"
    }

    border.width: 1
    border.color: {
        if (tone === "blue") return "#3a3a3c"
        if (tone === "green") return "#a9e2c9"
        if (tone === "amber") return "#d97706"
        if (tone === "red") return "#dc2626"
        if (tone === "purple") return "#d9c3fb"
        return "#e3e5e7"
    }

    Label {
        id: lbl
        anchors.centerIn: parent
        text: badge.text
        font.pixelSize: 10
        font.weight: Font.Medium
        color: {
            if (tone === "blue") return "#1d4ed8"
            if (tone === "green") return "#047857"
            if (tone === "amber") return "#b45309"
            if (tone === "red") return "#d62f2f"
            if (tone === "purple") return "#6d28d9"
            return "#6b7076"
        }
    }
}
