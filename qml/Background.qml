import QtQuick
import QtQuick.Shapes

// Vector mountain landscape (authored in a 1600x900 viewBox), scaled to cover
// the window and anchored to the bottom so the ridges always stay visible.
Item {
    id: root

    readonly property real s: Math.max(width / 1600, height / 900)

    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: Theme.dark ? "#14161c" : "#f6f1ee" }
            GradientStop { position: 0.55; color: Theme.dark ? "#1a1d25" : "#f1ece9" }
            GradientStop { position: 1.0; color: Theme.dark ? "#222833" : "#e9edf1" }
        }
    }

    Item {
        width: 1600
        height: 900
        scale: root.s
        transformOrigin: Item.TopLeft
        x: (root.width - 1600 * root.s) / 2
        y: root.height - 900 * root.s

        Shape {
            anchors.fill: parent
            layer.enabled: true
            layer.samples: 4

            component Ridge: ShapePath {
                property color top
                property color bottom
                property alias pathData: svg.path
                strokeColor: "transparent"
                fillGradient: LinearGradient {
                    x1: 0; y1: 200; x2: 0; y2: 900
                    GradientStop { position: 0.0; color: top }
                    GradientStop { position: 1.0; color: bottom }
                }
                PathSvg { id: svg }
            }

            Ridge {
                top: Theme.dark ? "#2b3342" : "#dde2ea"; bottom: Theme.dark ? "#30394a" : "#e8ebf0"
                pathData: "M0 540 L110 490 L190 505 L330 440 L480 410 L570 365 L700 305 L770 262 L820 232 L850 268 L900 292 L985 335 L1100 385 L1215 425 L1350 478 L1480 528 L1600 575 L1600 900 L0 900 Z"
            }
            Ridge {
                top: Theme.dark ? "#263040" : "#b9c8d4"; bottom: Theme.dark ? "#2c3749" : "#d4dde5"
                pathData: "M0 650 L90 605 L165 585 L265 545 L335 502 L420 468 L500 498 L640 545 L760 595 L880 604 L1000 655 L1120 695 L1250 705 L1380 645 L1500 622 L1600 668 L1600 900 L0 900 Z"
            }
            Ridge {
                top: Theme.dark ? "#1f2836" : "#93aebf"; bottom: Theme.dark ? "#263142" : "#c0cfda"
                pathData: "M0 765 L110 722 L230 702 L350 724 L470 762 L600 792 L740 782 L880 802 L1000 782 L1120 760 L1240 782 L1380 760 L1500 722 L1600 705 L1600 900 L0 900 Z"
            }
            Ridge {
                top: Theme.dark ? "#151b26" : "#547188"; bottom: Theme.dark ? "#1c2432" : "#7d9aab"
                pathData: "M0 838 L150 806 L300 826 L450 856 L600 874 L800 864 L1000 852 L1200 864 L1400 834 L1600 806 L1600 900 L0 900 Z"
            }
        }
    }
}
