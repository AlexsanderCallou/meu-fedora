// Relógio + clima num widget só (visual do antigo CenterGroup). Um clique abre
// o popup único (calendário + clima + local).
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC3
import org.kde.plasma.core as PlasmaCore
import "icons.js" as I

Item {
    id: g
    readonly property var d: root.d
    implicitWidth: row.implicitWidth
    implicitHeight: row.implicitHeight

    RowLayout {
        id: row
        anchors.fill: parent
        spacing: 9

        PC3.Label {
            Layout.alignment: Qt.AlignVCenter
            text: g.d ? Qt.locale().toString(g.d.now, "ddd d MMM").replace(/\./g, "") + "  " + Qt.formatTime(g.d.now, "HH:mm") : ""
            font.family: root.fontFamily
            font.pixelSize: 14
            font.bold: true
        }
        PC3.Label {
            Layout.alignment: Qt.AlignVCenter
            text: "·"
            visible: weatherIcon.visible
            opacity: 0.4
        }
        Glyph {
            id: weatherIcon
            Layout.alignment: Qt.AlignVCenter
            visible: !!(g.d && g.d.weatherOn && g.d.weather)
            d: g.d && g.d.weather ? I.weatherIcon(g.d.weather.code) : ""
            color: Kirigami.Theme.highlightColor
            size: 22
        }
        PC3.Label {
            Layout.alignment: Qt.AlignVCenter
            visible: weatherIcon.visible
            text: g.d && g.d.weather ? g.d.weather.temp + "°" : ""
            opacity: 0.75
        }
    }

    HoverHandler { cursorShape: Qt.PointingHandCursor }
    TapHandler { onTapped: root.toggle() }

    PlasmaCore.ToolTipArea {
        anchors.fill: parent
        mainText: g.d ? (g.d.weather && g.d.place
            ? g.d.place + " — " + I.weatherText(g.d.weather.code)
            : Qt.locale().toString(g.d.now, "dddd, d 'de' MMMM 'de' yyyy")) : ""
        active: mainText.length > 0
    }
}
