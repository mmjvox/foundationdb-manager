pragma Singleton
import QtQuick

QtObject {
    id: theme

    property bool dark: false

    function pick(l, d) { return dark ? d : l }

    readonly property color bg:            pick("#eef2f6", "#17181b")
    readonly property color surface:       pick("#ffffff", "#25272b")
    readonly property color surfaceAlt:    pick("#f5f6f6", "#1e1f22")
    readonly property color border:        pick("#eceeef", "#35373c")
    readonly property color borderStrong:  pick("#c9ccd6", "#4e5157")
    readonly property color borderHover:   pick("#a9adb8", "#6f737a")
    readonly property color hover:         pick("#ebecf0", "#34363b")
    readonly property color text:          pick("#0b0b0c", "#dfe1e5")
    readonly property color textDim:       pick("#6b7076", "#9da0a8")
    readonly property color textFaint:     pick("#9a9fa6", "#6f737a")
    readonly property color accent:        "#3574f0"
    readonly property color accentSoft:    pick("#d5dffb", "#2b3a66")
    readonly property color selection:     pick("#a6c5ff", "#214283")
    readonly property color selectedText:  pick("#000000", "#ffffff")
    readonly property color blueText:      pick("#1d4ed8", "#7ea6ff")
    readonly property color blueBg:        pick("#e9efff", "#1f2b4a")
    readonly property color warnBg:        pick("#fff5e3", "#3a2f1a")
    readonly property color warnBorder:    pick("#f6dcae", "#5c4a20")
    readonly property color warnText:      pick("#b45309", "#e9b44c")
    readonly property color warnPressed:   pick("#fbe9c6", "#4a3b1f")
    readonly property color dangerBg:      pick("#fdeeee", "#3b2225")
    readonly property color dangerBorder:  pick("#f5c6c6", "#6b3238")
    readonly property color dangerText:    pick("#d62f2f", "#f27b84")
    readonly property color dangerPressed: pick("#fadada", "#4a2a2e")
    readonly property color greenBg:       pick("#e4f7ee", "#1c3328")
    readonly property color greenBorder:   pick("#a9e2c9", "#2f6b50")
    readonly property color greenText:     pick("#047857", "#5fd3a3")
    readonly property color purpleBg:      pick("#f2eaff", "#2b2140")
    readonly property color purpleBorder:  pick("#d9c3fb", "#5b3f94")
    readonly property color purpleText:    pick("#6d28d9", "#c4a3f5")
    readonly property color shadow:        pick("#33202c40", "#80000000")
    readonly property color overlay:       pick("#66101418", "#99000000")
}
