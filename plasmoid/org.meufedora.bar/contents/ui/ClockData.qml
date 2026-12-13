// Dados do relógio + clima (Open-Meteo, sem chave; lat/lon na config).
import QtQuick
import org.kde.plasma.plasmoid

QtObject {
    id: c
    property date now: new Date()
    readonly property string lat: Plasmoid.configuration.lat
    readonly property string lon: Plasmoid.configuration.lon
    readonly property string place: Plasmoid.configuration.place
    readonly property bool weatherOn: lat.length > 0 && lon.length > 0
    property var weather: null      // { temp, code, days: [{date, code, max, min}] }

    property Timer clockTimer: Timer {
        interval: 1000; running: true; repeat: true; triggeredOnStart: true
        onTriggered: c.now = new Date()
    }
    property Timer weatherTimer: Timer {
        interval: 15 * 60 * 1000; running: c.weatherOn; repeat: true; triggeredOnStart: true
        onTriggered: c.fetchWeather()
    }
    onLatChanged: if (weatherOn) fetchWeather()

    function fetchWeather() {
        const url = "https://api.open-meteo.com/v1/forecast?latitude=" + lat + "&longitude=" + lon
            + "&current=temperature_2m,weather_code"
            + "&daily=weather_code,temperature_2m_max,temperature_2m_min&timezone=auto&forecast_days=5";
        const xhr = new XMLHttpRequest();
        xhr.onreadystatechange = function () {
            if (xhr.readyState !== XMLHttpRequest.DONE || xhr.status !== 200) return;
            try {
                const j = JSON.parse(xhr.responseText);
                const days = [];
                for (let i = 0; i < j.daily.time.length; i++) {
                    days.push({ date: j.daily.time[i], code: j.daily.weather_code[i],
                                max: Math.round(j.daily.temperature_2m_max[i]),
                                min: Math.round(j.daily.temperature_2m_min[i]) });
                }
                c.weather = { temp: Math.round(j.current.temperature_2m), code: j.current.weather_code, days: days };
            } catch (e) { console.warn("meu-fedora bar: clima inválido", e); }
        };
        xhr.open("GET", url);
        xhr.send();
    }
}
