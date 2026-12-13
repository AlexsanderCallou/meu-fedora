const ULTRAWIDE_MIN_ASPECT = 2.0;
const ULTRAWIDE_LEFT_SHARE = 0.6;
const STANDARD_LEFT_SHARE = 0.5;
const COLUMN_TOLERANCE = 0.02;
// Espaço (px) nas bordas e entre janelas — vibe Omarchy. Configurável via kwinrc
// [Script-custom-tile-60-40] gap=<px>.
const GAP = readConfig("gap", 8);
// Painel flutuante do Plasma: o KWin só reserva a espessura do painel, mas a
// janela do painel é maior (inclui a margem de flutuação). Se uma janela entrar
// nesse retângulo (+1px), o Plasma "desflutua" o painel e ele cola no monitor.
// Por isso a borda com painel começa logo depois da janela real do painel.
function dockEdges(output, raw) {
    const edges = { top: raw.y, bottom: raw.y + raw.height, left: raw.x, right: raw.x + raw.width };
    const list = workspace.stackingOrder;
    const cx = raw.x + raw.width / 2;
    const cy = raw.y + raw.height / 2;

    for (let i = 0; i < list.length; ++i) {
        const w = list[i];
        if (!w.dock || (output && w.output && w.output.name !== output.name)) {
            continue;
        }
        const g = w.frameGeometry;
        const horizontal = g.width >= g.height;
        if (horizontal && g.y + g.height / 2 < cy) {
            edges.top = Math.max(edges.top, Math.ceil(g.y + g.height) + 1);
        } else if (horizontal) {
            edges.bottom = Math.min(edges.bottom, Math.floor(g.y) - 1);
        } else if (g.x + g.width / 2 < cx) {
            edges.left = Math.max(edges.left, Math.ceil(g.x + g.width) + 1);
        } else {
            edges.right = Math.min(edges.right, Math.floor(g.x) - 1);
        }
    }
    return edges;
}

// Só janelas normais. Sem janela em foco, a "ativa" vira o papel de parede
// (janela desktop do plasmashell) — não pode ser movida.
function tileable() {
    const w = workspace.activeWindow;
    if (!w || !w.normalWindow || w.desktopWindow || w.dock || w.specialWindow || w.fullScreen) {
        return null;
    }
    return w;
}

function activeOutput(active) {
    return active.output || workspace.activeScreen;
}

function clientAreaFor(output, active) {
    const raw = output
        ? workspace.clientArea(KWin.MaximizeArea, output, workspace.currentDesktop)
        : workspace.clientArea(KWin.MaximizeArea, active);

    // gap normal nas bordas livres; na borda com painel, começa depois dele
    const e = dockEdges(output, raw);
    const top = Math.max(raw.y + GAP, e.top);
    const bottom = Math.min(raw.y + raw.height - GAP, e.bottom);
    const left = Math.max(raw.x + GAP, e.left);
    const right = Math.min(raw.x + raw.width - GAP, e.right);

    return {
        x: left,
        y: top,
        width: right - left,
        height: bottom - top
    };
}

function leftShare(output, area) {
    const geometry = output && output.geometry ? output.geometry : area;
    if (geometry.height <= 0) {
        return STANDARD_LEFT_SHARE;
    }

    return geometry.width / geometry.height >= ULTRAWIDE_MIN_ASPECT
        ? ULTRAWIDE_LEFT_SHARE
        : STANDARD_LEFT_SHARE;
}

function columnsFor(area, share) {
    const usable = area.width - GAP;
    const leftWidth = Math.round(usable * share);

    return {
        left: {
            x: area.x,
            width: leftWidth
        },
        right: {
            x: area.x + leftWidth + GAP,
            width: usable - leftWidth
        }
    };
}

function isColumn(active, area, share, side) {
    const geometry = active.frameGeometry;
    const column = columnsFor(area, share)[side];
    const tolerance = Math.max(8, area.width * COLUMN_TOLERANCE);

    return Math.abs(geometry.x - column.x) <= tolerance &&
        Math.abs(geometry.width - column.width) <= tolerance;
}

function placeColumn(active, area, share, side) {
    const column = columnsFor(area, share)[side];

    active.setMaximize(false, false);
    active.frameGeometry = {
        x: column.x,
        y: area.y,
        width: column.width,
        height: area.height
    };
}

function verticalOverlap(a, b) {
    return Math.min(a.y + a.height, b.y + b.height) - Math.max(a.y, b.y);
}

function adjacentOutput(current, direction) {
    const currentGeometry = current.geometry;
    const currentCenter = currentGeometry.x + currentGeometry.width / 2;
    const screens = workspace.screens;
    let best = null;
    let bestGap = Infinity;

    for (let i = 0; i < screens.length; ++i) {
        const candidate = screens[i];
        if (!candidate || candidate.name === current.name) {
            continue;
        }

        const geometry = candidate.geometry;
        if (verticalOverlap(geometry, currentGeometry) <= 0) {
            continue;
        }

        const candidateCenter = geometry.x + geometry.width / 2;
        if (direction > 0 ? candidateCenter <= currentCenter : candidateCenter >= currentCenter) {
            continue;
        }

        const gap = direction > 0
            ? geometry.x - (currentGeometry.x + currentGeometry.width)
            : currentGeometry.x - (geometry.x + geometry.width);

        if (Math.abs(gap) < bestGap) {
            bestGap = Math.abs(gap);
            best = candidate;
        }
    }

    return best;
}

function tileHorizontal(direction) {
    const active = tileable();
    if (!active) {
        return;
    }

    const output = activeOutput(active);
    const area = clientAreaFor(output, active);
    const share = leftShare(output, area);
    const side = direction > 0 ? "right" : "left";

    if (!isColumn(active, area, share, side)) {
        placeColumn(active, area, share, side);
        return;
    }

    const target = adjacentOutput(output, direction);
    if (!target) {
        return;
    }

    const targetArea = clientAreaFor(target, active);
    const targetShare = leftShare(target, targetArea);
    placeColumn(active, targetArea, targetShare, direction > 0 ? "left" : "right");
}

function currentColumn(active, area, share) {
    const geometry = active.frameGeometry;
    const columns = columnsFor(area, share);
    const tolerance = Math.max(8, area.width * COLUMN_TOLERANCE);

    if (Math.abs(geometry.x - columns.left.x) <= tolerance &&
        Math.abs(geometry.width - columns.left.width) <= tolerance) {
        return columns.left;
    }

    if (Math.abs(geometry.x - columns.right.x) <= tolerance &&
        Math.abs(geometry.width - columns.right.width) <= tolerance) {
        return columns.right;
    }

    return {
        x: area.x,
        width: area.width
    };
}

function tileVertical(direction) {
    const active = tileable();
    if (!active) {
        return;
    }

    const output = activeOutput(active);
    const area = clientAreaFor(output, active);
    const share = leftShare(output, area);
    const column = currentColumn(active, area, share);
    const height = Math.round((area.height - GAP) / 2);

    active.setMaximize(false, false);
    active.frameGeometry = {
        x: column.x,
        y: direction < 0 ? area.y : area.y + height + GAP,
        width: column.width,
        height: height
    };
}

// Maximizar com gap: a janela sozinha ocupando a tela, com o gap nas bordas.
// De novo = volta para a geometria anterior.
const savedGeometry = {};

function nearlyEqual(a, b) {
    const t = 4;
    return Math.abs(a.x - b.x) <= t && Math.abs(a.y - b.y) <= t &&
        Math.abs(a.width - b.width) <= t && Math.abs(a.height - b.height) <= t;
}

function toggleMaximizeGap() {
    const active = tileable();
    if (!active || !active.resizeable) {
        return;
    }

    const area = clientAreaFor(activeOutput(active), active);
    const key = String(active.internalId);
    const g = active.frameGeometry;

    if (nearlyEqual(g, area) && savedGeometry[key]) {
        active.frameGeometry = savedGeometry[key];
        delete savedGeometry[key];
        return;
    }

    savedGeometry[key] = { x: g.x, y: g.y, width: g.width, height: g.height };
    active.setMaximize(false, false);
    active.frameGeometry = { x: area.x, y: area.y, width: area.width, height: area.height };
}

registerShortcut(
    "Tile Maximize Gap",
    "Maximize the active window keeping the gap; again restores the previous size",
    "Meta+PgUp",
    function () {
        toggleMaximizeGap();
    }
);

registerShortcut(
    "Tile Left 60",
    "Tile active window to the left half and move it to the previous screen when already there",
    "Meta+Left",
    function () {
        tileHorizontal(-1);
    }
);

registerShortcut(
    "Tile Right 40",
    "Tile active window to the right half and move it to the next screen when already there",
    "Meta+Right",
    function () {
        tileHorizontal(1);
    }
);

registerShortcut(
    "Tile Up 50",
    "Tile active window to the top half of its column",
    "Meta+Up",
    function () {
        tileVertical(-1);
    }
);

registerShortcut(
    "Tile Down 50",
    "Tile active window to the bottom half of its column",
    "Meta+Down",
    function () {
        tileVertical(1);
    }
);
