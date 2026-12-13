import QtQuick
import QtQuick.Shapes
import org.kde.plasma.plasmoid

WallpaperItem {
    id: root

    // Horário local em minutos e três cores: céu, horizonte e silhueta.
    readonly property var phases: [
        [0,    "#34132f", "#853940", "#271526"],
        [330,  "#282047", "#a75c65", "#272640"],
        [480,  "#1c3b59", "#68a6aa", "#203850"],
        [780,  "#1c4661", "#72b6ad", "#254855"],
        [1080, "#46325f", "#cf805f", "#3a2a4a"],
        [1200, "#2c2450", "#986184", "#2d2347"],
        [1380, "#34132f", "#853940", "#271526"],
        [1440, "#34132f", "#853940", "#271526"]
    ]
    property int minuteOfDay: localMinute()
    readonly property var palette: paletteAt(minuteOfDay)

    function localMinute() {
        const now = new Date()
        return now.getHours() * 60 + now.getMinutes()
    }

    function mix(from, to, t) {
        const a = Qt.color(from)
        const b = Qt.color(to)
        return Qt.rgba(a.r + (b.r - a.r) * t,
                       a.g + (b.g - a.g) * t,
                       a.b + (b.b - a.b) * t, 1)
    }

    function paletteAt(minute) {
        let next = 1
        while (next < phases.length - 1 && minute >= phases[next][0])
            ++next
        const from = phases[next - 1]
        const to = phases[next]
        const t = (minute - from[0]) / (to[0] - from[0])
        const blend = t * t * (3 - 2 * t)
        return [mix(from[1], to[1], blend), mix(from[2], to[2], blend),
                mix(from[3], to[3], blend)]
    }

    Timer {
        interval: 30000
        running: true
        repeat: true
        onTriggered: root.minuteOfDay = root.localMinute()
    }

    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: root.palette[0] }
            GradientStop { position: 0.58; color: root.palette[1] }
            GradientStop { position: 1.0; color: root.palette[0] }
        }
    }

    Shape {
        id: hills
        anchors.fill: parent

        ShapePath {
            strokeWidth: -1
            fillColor: Qt.alpha(root.palette[2], 0.55)
            startX: 0; startY: hills.height * 0.64
            PathCubic {
                control1X: hills.width * 0.26; control1Y: hills.height * 0.29
                control2X: hills.width * 0.43; control2Y: hills.height * 0.88
                x: hills.width; y: hills.height * 0.46
            }
            PathLine { x: hills.width; y: hills.height }
            PathLine { x: 0; y: hills.height }
        }

        ShapePath {
            strokeWidth: -1
            fillColor: root.palette[2]
            startX: 0; startY: hills.height * 0.88
            PathCubic {
                control1X: hills.width * 0.38; control1Y: hills.height * 0.85
                control2X: hills.width * 0.56; control2Y: hills.height * 0.43
                x: hills.width; y: hills.height * 0.78
            }
            PathLine { x: hills.width; y: hills.height }
            PathLine { x: 0; y: hills.height }
        }
    }
}
