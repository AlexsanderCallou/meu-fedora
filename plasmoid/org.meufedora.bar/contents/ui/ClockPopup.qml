// Popup único do relógio: calendário + clima (atual + 5 dias) + configuração do
// local (geocodifica via Open-Meteo e grava lat/lon/place na config).
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC3
import org.kde.plasma.plasmoid
import org.kde.plasma.workspace.calendar as PlasmaCalendar
import "icons.js" as I

ColumnLayout {
    id: c
    readonly property var d: root.d
    readonly property var wx: d ? d.weather : null
    implicitWidth: Kirigami.Units.gridUnit * 22
    spacing: Kirigami.Units.smallSpacing

    // (a) calendário
    PlasmaCalendar.MonthView {
        Layout.fillWidth: true
        Layout.preferredHeight: Kirigami.Units.gridUnit * 16
        borderOpacity: 0.25
        today: d ? d.now : new Date()
    }

    Kirigami.Separator { Layout.fillWidth: true }

    // (b) clima: atual + previsão de 5 dias
    Kirigami.Heading { text: d && d.place ? d.place : "Clima"; level: 4; Layout.fillWidth: true; elide: Text.ElideRight }
    RowLayout {
        visible: !!wx
        spacing: Kirigami.Units.largeSpacing
        Glyph { d: wx ? I.weatherIcon(wx.code) : ""; color: Kirigami.Theme.highlightColor; size: 32; stroke: 1.4 }
        ColumnLayout {
            spacing: 0
            PC3.Label { text: wx ? wx.temp + "°" : ""; font.pixelSize: 24 }
            PC3.Label { text: wx ? I.weatherText(wx.code) : ""; opacity: 0.75 }
        }
    }
    Repeater {
        model: wx ? wx.days : []
        delegate: RowLayout {
            required property var modelData
            Layout.fillWidth: true
            PC3.Label {
                text: Qt.locale().toString(new Date(modelData.date + "T12:00:00"), "ddd d").replace(/\./g, "")
                Layout.preferredWidth: Kirigami.Units.gridUnit * 4
            }
            Glyph { d: I.weatherIcon(modelData.code); color: Kirigami.Theme.disabledTextColor; size: 15 }
            PC3.Label { text: I.weatherText(modelData.code); opacity: 0.75; Layout.fillWidth: true; elide: Text.ElideRight }
            PC3.Label { text: modelData.max + "° / " + modelData.min + "°" }
        }
    }

    Kirigami.Separator { Layout.fillWidth: true }

    // (c) configuração do local
    RowLayout {
        PC3.TextField {
            id: cityField
            Layout.fillWidth: true
            placeholderText: "Cidade (ex.: Terra Nova)"
            onAccepted: search()
        }
        PC3.Button {
            text: "Buscar"
            icon.name: "edit-find"
            enabled: cityField.text.length > 0
            onClicked: search()
        }
    }
    Repeater {
        id: results
        model: []
        delegate: PC3.Button {
            required property var modelData
            Layout.fillWidth: true
            text: modelData.name + (modelData.admin1 ? ", " + modelData.admin1 : "")
                + (modelData.country ? " (" + modelData.country + ")" : "")
            onClicked: choose(modelData)
        }
    }

    function search() {
        const url = "https://geocoding-api.open-meteo.com/v1/search?name="
            + encodeURIComponent(cityField.text) + "&count=5&language=pt&format=json";
        const xhr = new XMLHttpRequest();
        xhr.onreadystatechange = function () {
            if (xhr.readyState !== XMLHttpRequest.DONE || xhr.status !== 200) return;
            try { results.model = JSON.parse(xhr.responseText).results || []; }
            catch (e) { results.model = []; }
        };
        xhr.open("GET", url);
        xhr.send();
    }

    function choose(res) {
        Plasmoid.configuration.lat = String(res.latitude);
        Plasmoid.configuration.lon = String(res.longitude);
        let place = res.name;
        if (res.admin1) place += ", " + res.admin1;
        if (res.country_code) place += " (" + res.country_code + ")";
        Plasmoid.configuration.place = place;
        results.model = [];
        if (d) d.fetchWeather();
    }
}
