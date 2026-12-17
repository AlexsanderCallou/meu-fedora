import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "Scenes.js" as Scenes

Kirigami.FormLayout {
    id: settings

    // Propriedades injetadas pelo diálogo de configuração do Plasma.
    property var configDialog
    property var wallpaperConfiguration

    property alias formLayout: settings
    property string cfg_Scene: "procedural"
    property alias cfg_WeatherEnabled: weather.checked
    property string cfg_Latitude: ""
    property string cfg_Longitude: ""
    property string cfg_Place: ""

    property var matchingPlaces: []
    property var locationRequest: null
    property string searchMessage: ""

    function normalizedName(name) {
        return name.normalize("NFD").replace(/[\u0300-\u036f]/g, "").toLowerCase()
    }

    function clearSearch() {
        const previousRequest = locationRequest
        locationRequest = null
        if (previousRequest)
            previousRequest.abort()
        matchingPlaces = []
        searchMessage = ""
    }

    function searchCity() {
        const parts = cityField.text.trim().split(/\s*,\s*|\s+[-–—]\s+/)
        if (parts[0].length < 2)
            return

        clearSearch()
        const country = (parts[2] || "").trim()
        const countryIsCode = /^[A-Za-z]{2}$/.test(country)
        const url = "https://geocoding-api.open-meteo.com/v1/search?name="
            + encodeURIComponent(parts.slice(0, 2).join(", "))
            + "&count=30&language=pt&format=json"
            + (countryIsCode ? "&countryCode=" + country.toUpperCase() : "")

        const request = new XMLHttpRequest()
        locationRequest = request
        request.onreadystatechange = () => {
            if (request.readyState !== XMLHttpRequest.DONE || locationRequest !== request)
                return

            locationRequest = null
            try {
                if (request.status !== 200)
                    throw new Error()

                const places = JSON.parse(request.responseText).results || []
                matchingPlaces = places.filter(place => {
                    return Number.isFinite(place.latitude) && Number.isFinite(place.longitude)
                        && (!country || countryIsCode || normalizedName(place.country || "") === normalizedName(country))
                }).map(place => ({
                    label: [place.name, place.admin1, place.country || place.country_code].filter(Boolean).join(", "),
                    latitude: String(place.latitude),
                    longitude: String(place.longitude)
                }))
                if (matchingPlaces.length === 0)
                    searchMessage = "Nenhuma localidade encontrada."
            } catch (error) {
                searchMessage = "Falha ao buscar a cidade. Tente novamente."
            }
        }
        request.open("GET", url)
        request.send()
    }

    function selectPlace(index) {
        const place = matchingPlaces[index]
        cfg_Latitude = place.latitude
        cfg_Longitude = place.longitude
        cfg_Place = place.label
        cityField.clear()
        clearSearch()
    }

    Timer {
        interval: 10000
        running: settings.locationRequest !== null
        onTriggered: {
            settings.clearSearch()
            settings.searchMessage = "A busca demorou demais. Tente novamente."
        }
    }

    Controls.ComboBox {
        Kirigami.FormData.label: "Cenário"
        textRole: "name"
        currentIndex: Scenes.indexOf(settings.cfg_Scene)
        model: Scenes.entries
        onActivated: index => settings.cfg_Scene = Scenes.entries[index].id
    }

    Controls.CheckBox {
        id: weather
        text: "Ajustar a iluminação com o clima local"
    }

    RowLayout {
        Kirigami.FormData.label: "Cidade"
        visible: weather.checked

        Controls.TextField {
            id: cityField
            Layout.fillWidth: true
            placeholderText: "Ex.: Recife - Pernambuco - Brasil"
            onTextEdited: settings.clearSearch()
            onAccepted: settings.searchCity()
        }

        Controls.Button {
            text: "Buscar"
            enabled: cityField.text.trim().length >= 2 && settings.locationRequest === null
            onClicked: settings.searchCity()
        }
    }

    Controls.ComboBox {
        visible: weather.checked && count > 0
        model: settings.matchingPlaces
        textRole: "label"
        currentIndex: -1
        displayText: "Selecione a localidade"
        onActivated: index => settings.selectPlace(index)
    }

    Controls.Label {
        visible: weather.checked && (settings.locationRequest !== null || settings.searchMessage.length > 0)
        text: settings.locationRequest ? "Buscando localidade…" : settings.searchMessage
    }

    Controls.Label {
        Kirigami.FormData.label: "Localidade"
        visible: weather.checked && settings.cfg_Latitude.length > 0 && settings.cfg_Longitude.length > 0
        text: settings.cfg_Place || "Localidade já configurada"
    }
}
