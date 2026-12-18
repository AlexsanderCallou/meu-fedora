pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import QtQuick.Window
import org.kde.kirigami as Kirigami
import org.kde.layershell as LayerShell
import org.kde.milou as Milou
import org.kde.plasma.plasma5support as PlasmaSupport

Window {
    id: launcher
    title: "Farol"
    width: Screen.width
    height: Screen.height
    color: "transparent"
    flags: Qt.FramelessWindowHint
    visible: true

    LayerShell.Window.anchors: LayerShell.Window.AnchorTop | LayerShell.Window.AnchorBottom
                               | LayerShell.Window.AnchorLeft | LayerShell.Window.AnchorRight
    LayerShell.Window.layer: LayerShell.Window.LayerOverlay
    LayerShell.Window.exclusionZone: -1
    LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityExclusive
    LayerShell.Window.screenConfiguration: LayerShell.Window.ScreenFromCompositor
    LayerShell.Window.scope: "meu-fedora-launcher"

    onActiveChanged: if (active) search.forceActiveFocus()
    Component.onCompleted: search.forceActiveFocus()

    Shortcut {
        sequence: "Escape"
        onActivated: Qt.quit()
    }

    Shortcut {
        sequences: ["Ctrl+Return", "Ctrl+Enter"]
        enabled: search.text.trim().length > 0
        onActivated: launcher.searchWeb()
    }

    property bool webSelected: false
    property bool webPending: false
    property string webError: ""

    PlasmaSupport.DataSource {
        id: webCommand
        engine: "executable"
        connectedSources: []
        onNewData: (source, data) => {
            if (data["exit code"] === undefined)
                return

            disconnectSource(source)
            launcher.webPending = false
            if (data["exit code"] === 0) {
                Qt.quit()
            } else {
                launcher.webError = data.stdout?.trim() || "Não foi possível abrir a busca no navegador padrão."
                search.forceActiveFocus()
            }
        }
    }

    function quoteArgument(value) {
        return "'" + value.replace(/'/g, "'\\''") + "'"
    }

    function searchWeb() {
        if (webPending || !search.text.trim())
            return

        const executable = decodeURIComponent(Qt.resolvedUrl("web-search").toString().slice("file://".length))
        webError = ""
        webPending = true
        webCommand.connectSource(quoteArgument(executable) + " " + quoteArgument(search.text.trim()))
    }

    Milou.ResultsModel {
        id: results
        limit: 7
        queryString: search.text.trim()
        onQueryStringChanged: resultList.currentIndex = 0
        onQueryStringChangeRequested: (query, position) => {
            search.text = query
            search.cursorPosition = position
        }
    }

    // A abertura do app é assíncrona (KIO pede ao systemd uma unidade nova).
    // Encerrar o processo logo depois de run() pode cancelar o pedido; por isso
    // o conteúdo some na hora e o processo só termina depois. A janela não é
    // escondida: esconder a última janela encerra o Qt imediatamente.
    Timer {
        id: quitAfterLaunch
        interval: 1000
        onTriggered: Qt.quit()
    }

    function launchResult(index) {
        if (quitAfterLaunch.running || !results.run(results.index(index, 0)))
            return
        launcher.contentItem.visible = false
        LayerShell.Window.keyboardInteractivity = LayerShell.Window.KeyboardInteractivityNone
        quitAfterLaunch.start()
    }

    Item {
        anchors.fill: parent
        TapHandler { onTapped: Qt.quit() }
    }

    Rectangle {
        id: card
        anchors.centerIn: parent
        width: Math.min(560, parent.width - 32)
        height: content.implicitHeight + 24
        radius: 16
        color: Kirigami.Theme.backgroundColor
        border.color: Qt.alpha(Kirigami.Theme.highlightColor, 0.55)
        TapHandler { }

        ColumnLayout {
            id: content
            anchors.fill: parent
            anchors.margins: 12
            spacing: 8

            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                Kirigami.Icon {
                    source: "system-search"
                    color: Kirigami.Theme.highlightColor
                    Layout.preferredWidth: 22
                    Layout.preferredHeight: 22
                }

                Controls.TextField {
                    id: search
                    Layout.fillWidth: true
                    placeholderText: "Pesquisar aplicativos, arquivos e comandos"
                    color: Kirigami.Theme.textColor
                    placeholderTextColor: Kirigami.Theme.disabledTextColor
                    selectionColor: Kirigami.Theme.highlightColor
                    selectedTextColor: Kirigami.Theme.highlightedTextColor
                    font.pixelSize: 16
                    background: Item {}

                    onTextChanged: {
                        launcher.webSelected = false
                        launcher.webError = ""
                    }

                    onAccepted: {
                        if (launcher.webSelected)
                            launcher.searchWeb()
                        else if (resultList.count > 0)
                            launcher.launchResult(Math.max(resultList.currentIndex, 0))
                    }

                    Keys.onDownPressed: {
                        if (resultList.currentIndex < resultList.count - 1)
                            resultList.incrementCurrentIndex()
                        else if (text.trim())
                            launcher.webSelected = true
                    }

                    Keys.onUpPressed: {
                        if (launcher.webSelected)
                            launcher.webSelected = false
                        else if (resultList.currentIndex > 0)
                            resultList.decrementCurrentIndex()
                    }
                }
            }

            ListView {
                id: resultList
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(count, 7) * 42
                visible: search.text.trim().length > 0 && count > 0
                clip: true
                model: results

                delegate: Controls.AbstractButton {
                    id: result
                    required property int index
                    required property var model
                    width: ListView.view.width
                    height: 42
                    hoverEnabled: true
                    text: model.display
                    Accessible.name: model.display

                    onClicked: launcher.launchResult(index)

                    background: Rectangle {
                        radius: 9
                        color: (result.ListView.isCurrentItem && !launcher.webSelected) || result.hovered || result.activeFocus
                              ? Qt.alpha(Kirigami.Theme.highlightColor, 0.20) : "transparent"
                    }

                    contentItem: RowLayout {
                        spacing: 9

                        Kirigami.Icon {
                            source: result.model.decoration
                            Layout.preferredWidth: 20
                            Layout.preferredHeight: 20
                        }

                        Controls.Label {
                            Layout.fillWidth: true
                            text: result.model.display
                            color: Kirigami.Theme.textColor
                            elide: Text.ElideRight
                        }

                        Controls.Label {
                            text: result.model.category
                            color: Kirigami.Theme.disabledTextColor
                            font.pixelSize: 11
                        }
                    }
                }
            }

            Controls.AbstractButton {
                id: webAction
                visible: search.text.trim().length > 0
                enabled: !launcher.webPending
                Layout.fillWidth: true
                Layout.preferredHeight: 48
                hoverEnabled: true
                text: "Pesquisar na web"
                Accessible.description: "Usa o buscador configurado no navegador padrão"
                onClicked: launcher.searchWeb()

                background: Rectangle {
                    radius: 9
                    color: launcher.webSelected || webAction.hovered || webAction.activeFocus
                          ? Qt.alpha(Kirigami.Theme.highlightColor, 0.20) : "transparent"
                }

                contentItem: RowLayout {
                    spacing: 9

                    Kirigami.Icon {
                        source: "internet-web-browser"
                        Layout.preferredWidth: 20
                        Layout.preferredHeight: 20
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1

                        Controls.Label {
                            text: webAction.text
                            color: Kirigami.Theme.textColor
                        }

                        Controls.Label {
                            text: webAction.Accessible.description
                            color: Kirigami.Theme.disabledTextColor
                            font.pixelSize: 11
                        }
                    }

                    Controls.Label {
                        text: "Ctrl+Enter"
                        color: Kirigami.Theme.disabledTextColor
                        font.pixelSize: 11
                    }
                }
            }

            Controls.Label {
                visible: launcher.webError.length > 0
                Layout.fillWidth: true
                text: launcher.webError
                wrapMode: Text.WordWrap
                color: Kirigami.Theme.negativeTextColor
            }
        }
    }
}
