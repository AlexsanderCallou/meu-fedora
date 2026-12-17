.pragma library

// Escolha da variação do papel de parede por horário e clima.
// Regras: ai/specifications/2026-12-17-ciclo-do-dia-v1.md

var DEFAULT_SUNRISE = 360
var DEFAULT_SUNSET = 1080

function wrap(minute) {
    return ((minute % 1440) + 1440) % 1440
}

function phaseAt(minute, sunrise, sunset) {
    const rise = Number.isFinite(sunrise) ? sunrise : DEFAULT_SUNRISE
    const set = Number.isFinite(sunset) ? sunset : DEFAULT_SUNSET
    const noon = (rise + set) / 2
    const starts = [
        ["aurora", rise - 60],
        ["manha", rise + 30],
        ["meio-dia", noon - 90],
        ["tarde", noon + 90],
        ["crepusculo", set - 60],
        ["noite", set + 40]
    ]
    // Minutos contados a partir do início da aurora, para a noite atravessar a meia-noite.
    const offset = wrap(minute - starts[0][1])
    let phase = starts[0][0]
    for (const [name, start] of starts) {
        if (offset >= start - starts[0][1])
            phase = name
    }
    return phase
}

function climateFor(code) {
    const c = typeof code === "number" ? code : NaN
    if (c === 0 || c === 1)
        return "limpo"
    if (c === 2 || c === 3 || c === 45 || c === 48 || (c >= 71 && c <= 77) || c === 85 || c === 86)
        return "nublado"
    if ((c >= 51 && c <= 67) || (c >= 80 && c <= 82) || (c >= 95 && c <= 99))
        return "chuvoso"
    return "limpo"
}

function imageName(phase, climate) {
    return phase + "-" + climate + ".webp"
}

function minuteOfIso(text) {
    const match = /T(\d{2}):(\d{2})/.exec(text ?? "")
    return match ? Number(match[1]) * 60 + Number(match[2]) : NaN
}
