// Módulo da barra: ícone de linha + texto opcional, clicável (esq/meio/dir) e
// com rolagem. As cores vêm do tema do Plasma (color scheme Catppuccin/Tokyo/Nord).
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.core as PlasmaCore

Item {
    id: m
    property string icon: ""
    property string iconFill: ""
    property color iconColor: hover.hovered ? Kirigami.Theme.textColor : Kirigami.Theme.disabledTextColor
    property string text: ""
    property bool bold: false
    property color textColor: bold ? Kirigami.Theme.textColor : (hover.hovered ? Kirigami.Theme.textColor : Kirigami.Theme.disabledTextColor)
    property string tip: ""
    property string fontFamily: "monospace"
    property real iconSize: 22

    signal clicked()
    signal middleClicked()
    signal rightClicked()
    signal wheelUp()
    signal wheelDown()

    implicitWidth: row.implicitWidth
    implicitHeight: row.implicitHeight
    Layout.alignment: Qt.AlignVCenter

    RowLayout {
        id: row
        anchors.centerIn: parent
        spacing: 5
        Glyph {
            visible: m.icon.length > 0
            d: m.icon
            fill: m.iconFill
            color: m.iconColor
            size: m.iconSize
            Layout.alignment: Qt.AlignVCenter
        }
        Text {
            visible: m.text.length > 0
            text: m.text
            color: m.textColor
            font.family: m.fontFamily
            font.pixelSize: 14
            font.weight: m.bold ? Font.Medium : Font.Normal
            Layout.alignment: Qt.AlignVCenter
        }
    }

    HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }

    MouseArea {
        anchors.fill: parent
        anchors.margins: -4
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
        onClicked: mouse => {
            if (mouse.button === Qt.MiddleButton) m.middleClicked();
            else if (mouse.button === Qt.RightButton) m.rightClicked();
            else m.clicked();
        }
        onWheel: wheel => {
            if (wheel.angleDelta.y > 0) m.wheelUp(); else if (wheel.angleDelta.y < 0) m.wheelDown();
        }
    }

    PlasmaCore.ToolTipArea {
        anchors.fill: parent
        mainText: m.tip
        active: m.tip.length > 0
    }
}
