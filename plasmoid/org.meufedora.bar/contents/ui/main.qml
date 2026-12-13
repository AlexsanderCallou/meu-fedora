// meu-fedora bar — instâncias no painel do Plasma (config "mode"):
//   clock = relógio + clima (clique abre calendário + clima + local)
//   stats = CPU% e RAM% (clique abre o Monitor do Sistema)
//   workspaces = áreas de trabalho em números (clique troca de área)
// Os widgets com menu/clique (rede, volume, bluetooth, bateria, teclado, mídia)
// voltaram a ser os applets stock do KDE; aqui ficam relógio/clima, cpu/ram e áreas.
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasma5support as P5Support

PlasmoidItem {
    id: root

    readonly property string mode: Plasmoid.configuration.mode
    readonly property string fontFamily: Plasmoid.configuration.fontFamily

    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    preferredRepresentation: compactRepresentation

    // Abre/fecha o popup do modo "clock" (clicar de novo fecha).
    function toggle() { root.expanded = !root.expanded; }

    // Roda um comando sem bloquear (abrir o Monitor do Sistema etc.).
    P5Support.DataSource {
        id: shell
        engine: "executable"
        connectedSources: []
        onNewData: (source, data) => disconnectSource(source)
    }
    function exec(cmd) { shell.connectSource(cmd); }

    // Dados ao vivo: só os do modo desta instância. Os arquivos carregados por
    // Loader enxergam os ids deste arquivo (root, d).
    Loader {
        id: dataLoader
        source: root.mode === "clock" ? "ClockData.qml"
              : root.mode === "stats" ? "StatsData.qml"
              : root.mode === "workspaces" ? "WorkspacesData.qml" : ""
    }
    readonly property var d: dataLoader.item

    // Largura = conteúdo (sem isso o painel dá um tamanho fixo e corta a RAM).
    compactRepresentation: Loader {
        Layout.minimumWidth: item ? item.implicitWidth : 0
        Layout.preferredWidth: item ? item.implicitWidth : 0
        Layout.maximumWidth: item ? item.implicitWidth : 0
        Layout.fillHeight: true
        source: root.mode === "clock" ? "ClockGroup.qml"
              : root.mode === "stats" ? "StatsGroup.qml"
              : root.mode === "workspaces" ? "WorkspacesGroup.qml" : ""
    }

    fullRepresentation: Item {
        Layout.preferredWidth: popupLoader.item ? popupLoader.item.implicitWidth : 320
        Layout.preferredHeight: popupLoader.item ? popupLoader.item.implicitHeight : 320
        Layout.minimumWidth: Layout.preferredWidth
        Layout.minimumHeight: Layout.preferredHeight
        Loader {
            id: popupLoader
            anchors.fill: parent
            active: root.mode === "clock" && root.expanded
            source: "ClockPopup.qml"
        }
    }
}
