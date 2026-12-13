.pragma library
// SVGs de linha do protótipo (prototypes/omarchy-catppuccin.html), convertidos
// para path puro (rect/circle -> path) para o QtQuick.Shapes.

function c(cx, cy, r) {
    return "M" + (cx - r) + " " + cy + "a" + r + " " + r + " 0 1 0 " + (2 * r) + " 0"
         + "a" + r + " " + r + " 0 1 0 " + (-2 * r) + " 0";
}
function rr(x, y, w, h, r) {
    return "M" + (x + r) + " " + y + "h" + (w - 2 * r) + "a" + r + " " + r + " 0 0 1 " + r + " " + r
         + "v" + (h - 2 * r) + "a" + r + " " + r + " 0 0 1 " + (-r) + " " + r
         + "h" + (-(w - 2 * r)) + "a" + r + " " + r + " 0 0 1 " + (-r) + " " + (-r)
         + "v" + (-(h - 2 * r)) + "a" + r + " " + r + " 0 0 1 " + r + " " + (-r) + "z";
}

var music = "M9 18V5l10-2v13" + c(6, 18, 3) + c(16, 16, 3);
var cloud = "M7 18a4 4 0 0 1 0-8 5.5 5.5 0 0 1 10.5 1.5A3.5 3.5 0 0 1 17 18z";
var sun = c(12, 12, 4) + "M12 2.5v2M12 19.5v2M2.5 12h2M19.5 12h2M5.3 5.3l1.4 1.4M17.3 17.3l1.4 1.4M5.3 18.7l1.4-1.4M17.3 6.7l1.4-1.4";
var rain = cloud + "M9 20.5l-1 2M13 20.5l-1 2M17 20.5l-1 2";
var storm = cloud + "M12.5 13.5l-2 3.5h3l-2 3.5";
var snow = cloud + "M9 21h0.01M12.5 21.5h0.01M16 21h0.01";
var fog = "M4 10h16M6 14h12M4 18h16";
var keyboard = rr(2, 6, 20, 12, 2) + "M6 10h0.01M10 10h0.01M14 10h0.01M18 10h0.01M7 14h10";
var bluetooth = "M8 7.5l8 9-4 3V4.5l4 3-8 9";
var wifi = "M3 8.5a15 15 0 0 1 18 0M6.5 12a10 10 0 0 1 11 0M9.8 15.4a5 5 0 0 1 4.4 0";
var wifiDot = c(12, 19, 1.1);
var wired = rr(4, 4, 16, 10, 1.5) + "M8 14v3M12 14v3M16 14v3M6 20h12M8 8v2M12 8v2M16 8v2";
var offline = "M3 3l18 18";
var cpu = rr(6, 6, 12, 12, 2) + "M10 10h4v4h-4z" + "M9 3v3M15 3v3M9 18v3M15 18v3M3 9h3M3 15h3M18 9h3M18 15h3";
var ram = rr(2.5, 7, 19, 8, 1.3) + "M6 15v3M10 15v3M14 15v3M18 15v3M7 10v2M11 10v2M15 10v2";
var speaker = "M5 9v6h3l4 3V6L8 9H5z";
var volLow = speaker + "M15 9.5a3.5 3.5 0 0 1 0 5";
var volHigh = volLow + "M17.5 7a7 7 0 0 1 0 10";
var volMute = speaker + "M16 9.5l5 5M21 9.5l-5 5";
var battery = rr(2.5, 8, 16, 8, 2.2) + "M20.6 10.5v3";
var bolt = "M11 9.5l-2 3h3l-2 3";
var menu = "M12 2.6l8.3 4.7v9.4L12 21.4 3.7 16.7V7.3z" + "M10 7.6v8.8M10 12l3.8-4.4M10 12l3.8 4.4";
var play = "M8 5v14l11-7z";
var pause = "M8 5v14M16 5v14";
var next = "M6 5l9 7-9 7zM18 5v14";
var prev = "M18 5l-9 7 9 7zM6 5v14";
var gear = c(12, 12, 3) + "M12 2.5v3M12 18.5v3M2.5 12h3M18.5 12h3M5.3 5.3l2.1 2.1M16.6 16.6l2.1 2.1M5.3 18.7l2.1-2.1M16.6 7.4l2.1-2.1";
var check = "M5 12.5l4.5 4.5L19 7.5";
var lock = rr(5, 11, 14, 9, 2) + "M8 11V8a4 4 0 0 1 8 0v3";

// Código WMO (Open-Meteo) -> ícone + descrição
function weatherIcon(code) {
    if (code === 0 || code === 1) return sun;
    if (code === 2 || code === 3) return cloud;
    if (code === 45 || code === 48) return fog;
    if (code >= 71 && code <= 77 || code === 85 || code === 86) return snow;
    if (code >= 95) return storm;
    if (code >= 51) return rain;
    return cloud;
}
var WMO = {
    0: "céu limpo", 1: "predominantemente limpo", 2: "parcialmente nublado",
    3: "nublado", 45: "neblina", 48: "neblina com geada", 51: "garoa leve",
    53: "garoa", 55: "garoa forte", 56: "garoa congelante", 57: "garoa congelante forte",
    61: "chuva leve", 63: "chuva", 65: "chuva forte", 66: "chuva congelante leve",
    67: "chuva congelante", 71: "neve leve", 73: "neve", 75: "neve forte",
    77: "grãos de neve", 80: "pancadas leves", 81: "pancadas", 82: "pancadas fortes",
    85: "pancadas de neve leves", 86: "pancadas de neve", 95: "trovoada",
    96: "trovoada com granizo", 99: "trovoada forte"
};
function weatherText(code) { return WMO[code] !== undefined ? WMO[code] : ("código " + code); }
