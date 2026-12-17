.pragma library

var entries = [
    { id: "procedural", name: "Paisagem procedural" },
    { id: "sertao-vivo", name: "Sertão Vivo", cycle: true },
    { id: "sertao", name: "Sertão" },
    { id: "sertao-cartoon", name: "Sertão Cartoon" },
    { id: "horizonte", name: "Horizonte" },
    { id: "horizonte-nord", name: "Horizonte Nord" },
    { id: "refugio-penthouse", name: "Refúgio Penthouse" },
    { id: "refugio-hacker", name: "Refúgio Hacker" },
    { id: "refugio-pixel", name: "Refúgio Pixel" }
]

function indexOf(id) {
    return Math.max(0, entries.findIndex(scene => scene.id === id))
}
