import QtQuick
import QtQuick.Effects

// Soft drop shadow drawn behind the parent card (parent's own fill paints on top).
Rectangle {
    anchors.fill: parent
    z: -1
    radius: parent.radius
    color: Theme.surface
    layer.enabled: true
    layer.effect: MultiEffect {
        shadowEnabled: true
        shadowColor: Theme.shadow
        shadowBlur: 0.9
        shadowVerticalOffset: 4
        shadowOpacity: 1.0
    }
}
