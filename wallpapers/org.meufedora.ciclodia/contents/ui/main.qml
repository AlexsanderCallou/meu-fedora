import QtQuick
import QtQuick.Shapes
import org.kde.plasma.plasmoid
import "Scenes.js" as Scenes
import "Cycle.js" as Cycle

WallpaperItem {
    id: root

    readonly property string scene: configuration?.Scene ?? "procedural"
    readonly property string sceneId: Scenes.entries[Scenes.indexOf(scene)].id
    // Cenário com uma imagem por horário × clima (sem véu de cor).
    readonly property bool cycleScene: Scenes.entries[Scenes.indexOf(scene)].cycle === true
    readonly property string phase: Cycle.phaseAt(minuteOfDay, weather.sunrise, weather.sunset)
    readonly property string climate: Cycle.climateFor(weather.weatherCode)
    readonly property string cycleSource: cycleScene
        ? "../images/" + sceneId + "/" + Cycle.imageName(phase, climate) : ""
    readonly property bool artReady: cycleScene
        ? layerA.status === Image.Ready || layerB.status === Image.Ready
        : art.status === Image.Ready
    // Duas camadas para a fusão: a nova imagem carrega escondida e aparece por cima.
    property bool showA: true
    property string sourceA: ""
    property string sourceB: ""

    // Horário em minutos, cores de céu/horizonte/silhueta e intensidade da luz.
    readonly property var phases: [
        [0,    "#34132f", "#853940", "#271526", 0.66],
        [330,  "#282047", "#a75c65", "#272640", 0.51],
        [480,  "#1c3b59", "#68a6aa", "#203850", 0.11],
        [780,  "#1c4661", "#72b6ad", "#254855", 0.03],
        [1080, "#46325f", "#cf805f", "#3a2a4a", 0.27],
        [1200, "#2c2450", "#986184", "#2d2347", 0.52],
        [1380, "#34132f", "#853940", "#271526", 0.66],
        [1440, "#34132f", "#853940", "#271526", 0.66]
    ]
    property int minuteOfDay: localMinute()
    readonly property var scenePalette: paletteAt(minuteOfDay)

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
                mix(from[3], to[3], blend), from[4] + (to[4] - from[4]) * blend]
    }

    onCycleSourceChanged: showCycle(cycleSource)
    Component.onCompleted: showCycle(cycleSource)

    function showCycle(source) {
        if (source === "" || source === (showA ? sourceA : sourceB))
            return
        if (showA)
            sourceB = source
        else
            sourceA = source
    }

    function layerStatus(isA, status) {
        if (status === Image.Ready && isA !== showA && (isA ? sourceA : sourceB) !== "")
            showA = isA
        else if (status === Image.Error) {
            const base = "../images/" + sceneId + "/base.webp"
            if (isA && sourceA !== base)
                sourceA = base
            else if (!isA && sourceB !== base)
                sourceB = base
        }
    }

    Timer {
        interval: 30000
        running: true
        repeat: true
        onTriggered: root.minuteOfDay = root.localMinute()
    }

    Weather {
        id: weather
        enabledByUser: root.configuration?.WeatherEnabled ?? false
        latitude: root.configuration?.Latitude ?? ""
        longitude: root.configuration?.Longitude ?? ""
    }

    Rectangle {
        anchors.fill: parent
        visible: !root.artReady
        gradient: Gradient {
            GradientStop { position: 0.0; color: root.scenePalette[0] }
            GradientStop { position: 0.58; color: root.scenePalette[1] }
            GradientStop { position: 1.0; color: root.scenePalette[0] }
        }
    }

    Shape {
        id: hills
        anchors.fill: parent
        visible: !root.artReady

        ShapePath {
            strokeWidth: -1
            fillColor: Qt.alpha(root.scenePalette[2], 0.55)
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
            fillColor: root.scenePalette[2]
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
    Image {
        id: art
        anchors.fill: parent
        source: root.sceneId === "procedural" || root.cycleScene ? "" : "../images/" + root.sceneId + "/base.webp"
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        visible: status === Image.Ready
    }

    Rectangle {
        anchors.fill: parent
        visible: art.visible
        gradient: Gradient {
            GradientStop {
                position: 0
                color: Qt.alpha(root.scenePalette[0], root.scenePalette[3])
                Behavior on color { ColorAnimation { duration: 1500 } }
            }
            GradientStop {
                position: 0.58
                color: Qt.alpha(root.scenePalette[1], root.scenePalette[3] * 0.42)
                Behavior on color { ColorAnimation { duration: 1500 } }
            }
            GradientStop {
                position: 1
                color: Qt.alpha(root.scenePalette[2], root.scenePalette[3] * 0.85)
                Behavior on color { ColorAnimation { duration: 1500 } }
            }
        }
    }

    Image {
        id: layerA
        anchors.fill: parent
        visible: root.cycleScene
        source: root.sourceA
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        opacity: root.showA ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 3000 } }
        onStatusChanged: root.layerStatus(true, status)
    }

    Image {
        id: layerB
        anchors.fill: parent
        visible: root.cycleScene
        source: root.sourceB
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        opacity: root.showA ? 0 : 1
        Behavior on opacity { NumberAnimation { duration: 3000 } }
        onStatusChanged: root.layerStatus(false, status)
    }

    Rectangle {
        anchors.fill: parent
        visible: !root.cycleScene
        color: "#344557"
        opacity: weather.cloudiness * 0.23
        Behavior on opacity { NumberAnimation { duration: 1500 } }
    }
}
