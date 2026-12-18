.pragma library

// Escolha da variação do papel de parede por horário e clima.
// Regras: ai/specifications/2026-12-17-ciclo-do-dia-v1.md

var DEFAULT_SUNRISE = 360
var DEFAULT_SUNSET = 1080

function wrap(minute) {
    return ((minute % 1440) + 1440) % 1440
}

var BLEND_MINUTES = 60

// Início de cada horário, na ordem do dia (tabela da spec).
function phaseStarts(sunrise, sunset) {
    const rise = Number.isFinite(sunrise) ? sunrise : DEFAULT_SUNRISE
    const set = Number.isFinite(sunset) ? sunset : DEFAULT_SUNSET
    const noon = (rise + set) / 2
    return [
        ["aurora", rise - 60],
        ["manha", rise + 30],
        ["meio-dia", noon - 90],
        ["tarde", noon + 90],
        ["crepusculo", set - 60],
        ["noite", set + 40]
    ]
}

function phaseAt(minute, sunrise, sunset) {
    const starts = phaseStarts(sunrise, sunset)
    // Minutos contados a partir do início da aurora, para a noite atravessar a meia-noite.
    const offset = wrap(minute - starts[0][1])
    let phase = starts[0][0]
    for (const [name, start] of starts) {
        if (offset >= start - starts[0][1])
            phase = name
    }
    return phase
}

// Mistura do horário anterior (from) com o seguinte (to) numa janela centrada
// em cada virada; t é o peso de "to". Fora das janelas: from = to, t = 1.
function blendAt(minute, sunrise, sunset) {
    const starts = phaseStarts(sunrise, sunset)
    let shortest = Infinity
    for (let i = 0; i < starts.length; i++)
        shortest = Math.min(shortest, wrap(starts[(i + 1) % starts.length][1] - starts[i][1]))
    const half = Math.min(BLEND_MINUTES, shortest) / 2
    for (let i = 0; i < starts.length; i++) {
        const distance = wrap(minute - starts[i][1] + 720) - 720
        if (distance >= -half && distance < half) {
            const s = (distance + half) / (2 * half)
            return { from: starts[(i + starts.length - 1) % starts.length][0], to: starts[i][0], t: s * s * (3 - 2 * s) }
        }
    }
    const phase = phaseAt(minute, sunrise, sunset)
    return { from: phase, to: phase, t: 1 }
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

