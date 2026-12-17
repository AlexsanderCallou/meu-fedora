import QtQuick
import "Cycle.js" as Cycle

Item {
    id: weather
    property bool enabledByUser: false
    property string latitude: ""
    property string longitude: ""
    readonly property bool configured: enabledByUser && latitude.trim() !== "" && longitude.trim() !== ""
        && Math.abs(Number(latitude)) <= 90 && Math.abs(Number(longitude)) <= 180
    property real cloudiness: 0
    // Código WMO do tempo atual e nascer/pôr do sol de hoje (minutos do dia); NaN = sem dado.
    property real weatherCode: NaN
    property real sunrise: NaN
    property real sunset: NaN

    onConfiguredChanged: {
        if (!configured) {
            cloudiness = 0
            weatherCode = NaN
            sunrise = NaN
            sunset = NaN
        }
        refresh.restart()
    }
    onLatitudeChanged: refresh.restart()
    onLongitudeChanged: refresh.restart()

    Timer {
        id: refresh
        interval: 250
        onTriggered: weather.fetchCloudiness()
    }

    Timer {
        interval: 30 * 60 * 1000
        running: weather.configured
        repeat: true
        triggeredOnStart: true
        onTriggered: refresh.restart()
    }

    function fetchCloudiness() {
        if (!configured)
            return

        const requestLatitude = Number(latitude)
        const requestLongitude = Number(longitude)
        const request = new XMLHttpRequest()
        request.onreadystatechange = () => {
            if (request.readyState !== XMLHttpRequest.DONE || !configured
                || requestLatitude !== Number(latitude)
                || requestLongitude !== Number(longitude))
                return

            if (request.status !== 200) {
                cloudiness = 0
                weatherCode = NaN
                return
            }

            try {
                const data = JSON.parse(request.responseText)
                const cover = Number(data.current?.cloud_cover)
                if (Number.isFinite(cover))
                    cloudiness = Math.max(0, Math.min(1, cover / 100))
                const code = data.current?.weather_code
                weatherCode = typeof code === "number" ? code : NaN
                sunrise = Cycle.minuteOfIso(data.daily?.sunrise?.[0])
                sunset = Cycle.minuteOfIso(data.daily?.sunset?.[0])
            } catch (error) {
                console.warn("Ciclo do Dia: resposta de clima inválida", error)
            }
        }
        request.open("GET", "https://api.open-meteo.com/v1/forecast?latitude="
            + requestLatitude + "&longitude=" + requestLongitude + "&current=cloud_cover,weather_code&daily=sunrise,sunset&timezone=auto&forecast_days=1")
        request.send()
    }
}
