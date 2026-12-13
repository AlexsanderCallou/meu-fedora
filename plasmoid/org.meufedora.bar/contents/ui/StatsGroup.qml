// CPU% e RAM%. Clique abre o Monitor do Sistema.
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "icons.js" as I

RowLayout {
    id: g
    readonly property var d: root.d
    spacing: 10

    Mod {
        icon: I.cpu
        fontFamily: root.fontFamily
        text: g.d ? g.d.cpuPct + "%" : ""
        textColor: g.d && g.d.cpuPct >= 85 ? Kirigami.Theme.negativeTextColor : Kirigami.Theme.textColor
        tip: "CPU — clique: Monitor do Sistema"
        onClicked: root.exec("plasma-systemmonitor")
    }
    Mod {
        icon: I.ram
        fontFamily: root.fontFamily
        text: g.d ? g.d.ramPct + "%" : ""
        textColor: g.d && g.d.ramPct >= 85 ? Kirigami.Theme.negativeTextColor : Kirigami.Theme.textColor
        tip: "Memória RAM — clique: Monitor do Sistema"
        onClicked: root.exec("plasma-systemmonitor")
    }
}
