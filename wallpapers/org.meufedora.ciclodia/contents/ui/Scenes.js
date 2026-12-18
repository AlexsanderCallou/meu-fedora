.pragma library

var entries = [
    { id: "procedural", name: "Paisagem procedural" },
    { id: "sertao-vivo", name: "Sertão Vivo", cycle: true },
    { id: "sertao", name: "Sertão", cycle: true },
    { id: "sertao-cartoon", name: "Sertão Cartoon", cycle: true },
    { id: "horizonte", name: "Horizonte", cycle: true },
    { id: "horizonte-nord", name: "Horizonte Nord", cycle: true },
    { id: "refugio-penthouse", name: "Refúgio Penthouse", cycle: true },
    { id: "refugio-hacker", name: "Refúgio Hacker", cycle: true },
    { id: "refugio-pixel", name: "Refúgio Pixel", cycle: true }
]

function indexOf(id) {
    return Math.max(0, entries.findIndex(scene => scene.id === id))
}
