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
    readonly property string climate: Cycle.climateFor(weather.weatherCode)
    // Mistura do horário anterior com o seguinte perto de cada virada (janela de 60 min).
    readonly property var blend: Cycle.blendAt(minuteOfDay, weather.sunrise, weather.sunset)
    // Cenário + clima: quando muda, a nova combinação aparece por cima num fade.
    readonly property string cycleKey: cycleScene ? sceneId + "/" + climate : ""
    readonly property bool artReady: cycleScene ? groupA.ready || groupB.ready : art.status === Image.Ready
    property bool showA: true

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
    property real minuteOfDay: localMinute()
    readonly property var scenePalette: paletteAt(minuteOfDay)

    function localMinute() {
        const now = new Date()
        return now.getHours() * 60 + now.getMinutes() + now.getSeconds() / 60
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

    onCycleKeyChanged: syncCycle()
    Component.onCompleted: syncCycle()

    // Uma troca por vez: durante o fade, o grupo de baixo segue 100% visível.
    // O grupo escondido carrega a combinação nova e vira o de cima quando as
    // duas imagens dele estão prontas.
    function syncCycle() {
        if (cycleFade.running)
            return
        const shown = showA ? groupA : groupB
        const hidden = showA ? groupB : groupA
        hidden.key = cycleKey === shown.key ? "" : cycleKey
        flipWhenReady()
    }

    function flipWhenReady() {
        const shown = showA ? groupA : groupB
        const hidden = showA ? groupB : groupA
        if (cycleFade.running || hidden.key === "" || hidden.key !== cycleKey || !hidden.ready)
            return
        showA = !showA
        // Primeira imagem: não há nada embaixo para o fade partir, então aparece direto.
        if (shown.key === "") {
            hidden.opacity = 1
            syncCycle()
            return
        }
        // Mesmo cenário: troca de clima (20 s). Outro cenário: 1,5 s.
        const sameScene = shown.key.split("/")[0] === hidden.key.split("/")[0]
        cycleFade.duration = sameScene ? 20000 : 1500
        cycleFade.target = hidden
        cycleFade.start()
    }

    NumberAnimation {
        id: cycleFade
        property: "opacity"
        from: 0
        to: 1
        onFinished: root.syncCycle()
    }

    component CycleImage: Image {
        property string wanted: ""
        property string failedFor: ""
        property string base: ""
        // Pronta, ou sem mais o que tentar (nem a variação nem a base.webp abriram).
        readonly property bool settled: status === Image.Ready || (status === Image.Error && source === base)
        anchors.fill: parent
        source: wanted !== "" && failedFor === wanted ? base : wanted
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        onStatusChanged: if (status === Image.Error && source !== base) failedFor = wanted
    }

    // Grupo = cenário + clima. Embaixo o horário anterior, em cima o seguinte com peso t.
    component CycleGroup: Item {
        property string key: ""
        property var blend: ({ from: "", to: "", t: 1 })
        readonly property string folder: key === "" ? "" : "../images/" + key.split("/")[0] + "/"
        readonly property string climate: key.split("/")[1] ?? ""
        readonly property bool ready: key !== "" && lower.settled && upper.settled
        anchors.fill: parent
        visible: key !== ""

        CycleImage {
            id: lower
            base: parent.folder + "base.webp"
            wanted: parent.folder === "" ? "" : parent.folder + Cycle.imageName(parent.blend.from, parent.climate)
        }
        CycleImage {
            id: upper
            base: parent.folder + "base.webp"
            wanted: parent.folder === "" ? "" : parent.folder + Cycle.imageName(parent.blend.to, parent.climate)
            opacity: parent.blend.t
        }
    }

    Timer {
        interval: 10000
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

    CycleGroup {
        id: groupA
        z: root.showA ? 1 : 0
        visible: root.cycleScene && key !== ""
        blend: root.blend
        onReadyChanged: root.flipWhenReady()
    }

    CycleGroup {
        id: groupB
        z: root.showA ? 0 : 1
        visible: root.cycleScene && key !== ""
        blend: root.blend
        onReadyChanged: root.flipWhenReady()
    }

    Rectangle {
        anchors.fill: parent
        visible: !root.cycleScene
        color: "#344557"
        opacity: weather.cloudiness * 0.23
        Behavior on opacity { NumberAnimation { duration: 1500 } }
    }
}
