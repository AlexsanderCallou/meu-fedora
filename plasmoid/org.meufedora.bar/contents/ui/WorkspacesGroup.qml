// Carrossel de áreas de trabalho (números, estilo do protótipo Omarchy):
// ativa = accent + sublinhado; clique troca de área via D-Bus do KWin.
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC3

Item {
    id: g
    readonly property var d: root.d
    readonly property int mediaGap: d && d.mediaApplet && d.hasMedia ? 8 : 0
    implicitWidth: row.implicitWidth + mediaGap
    implicitHeight: row.implicitHeight

    RowLayout {
        id: row
        anchors.fill: parent
        anchors.rightMargin: g.mediaGap
        spacing: 11

        Repeater {
            model: g.d ? g.d.count : 0
            delegate: Item {
                id: ws
                Layout.preferredWidth: num.implicitWidth
                Layout.preferredHeight: num.implicitHeight + 5
                readonly property bool active: g.d ? String(g.d.ids[index]) === g.d.current : false

                PC3.Label {
                    id: num
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: parent.top
                    text: index + 1
                    font.family: root.fontFamily
                    font.pixelSize: 14
                    font.bold: ws.active
                    color: ws.active ? Kirigami.Theme.highlightColor : Kirigami.Theme.disabledTextColor
                }
                Rectangle {
                    anchors.top: num.bottom
                    anchors.topMargin: 2
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: num.implicitWidth
                    height: 2
                    radius: 1
                    color: Kirigami.Theme.highlightColor
                    visible: ws.active
                }
                HoverHandler { cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: g.switchTo(index) }
            }
        }
    }

    function switchTo(i) {
        if (!g.d || !g.d.ids || i < 0 || i >= g.d.count) return;
        root.exec("qdbus-qt6 org.kde.KWin /VirtualDesktopManager org.freedesktop.DBus.Properties.Set org.kde.KWin.VirtualDesktopManager current " + g.d.ids[i]);
    }
}
