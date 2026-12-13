// Áreas de trabalho: id, contagem e atual (VirtualDesktopInfo do taskmanager).
import QtQuick
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.private.mpris as Mpris
import org.kde.plasma.plasmoid
import org.kde.taskmanager as TaskManager

QtObject {
    id: w
    property var info: TaskManager.VirtualDesktopInfo { }
    readonly property int count: info.numberOfDesktops
    readonly property var ids: info.desktopIds
    readonly property string current: String(info.currentDesktop || "")

    property Mpris.Mpris2Model players: Mpris.Mpris2Model {}
    readonly property var player: players.currentPlayer
    readonly property bool hasMedia: !!player && (
        player.playbackStatus === Mpris.PlaybackStatus.Playing ||
        (player.playbackStatus === Mpris.PlaybackStatus.Paused &&
         !!(player.track || player.artist || player.artUrl.toString())))

    readonly property var mediaApplet: Plasmoid.containment?.applets.find(
        applet => applet.pluginName === "org.kde.plasma.mediacontroller") ?? null

    // Apenas o controlador avulso deste painel. A bandeja mantém suas preferências.
    property Connections mediaStatusChanges: Connections {
        target: w.mediaApplet
        function onStatusChanged() {
            if (!w.hasMedia && w.mediaApplet.status !== PlasmaCore.Types.HiddenStatus)
                w.mediaApplet.status = PlasmaCore.Types.HiddenStatus
        }
    }
    property Binding mediaVisibility: Binding {
        target: w.mediaApplet
        property: "status"
        when: !!w.mediaApplet && !w.hasMedia
        value: PlasmaCore.Types.HiddenStatus
    }
}
