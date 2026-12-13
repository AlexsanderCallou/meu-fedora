function indexOfDesktop(id) {
    const list = workspace.desktops;
    for (let i = 0; i < list.length; ++i) {
        if (list[i].id === id) {
            return i;
        }
    }
    return -1;
}

function desktopById(id) {
    const list = workspace.desktops;
    for (let i = 0; i < list.length; ++i) {
        if (list[i].id === id) {
            return list[i];
        }
    }
    return null;
}

function isMovable(window) {
    if (window.deleted || window.dock || window.desktopWindow ||
        window.notification || window.splash || window.onScreenDisplay) {
        return false;
    }
    return true;
}

function moveWindows(from, to) {
    const windows = workspace.windowList();
    for (let i = 0; i < windows.length; ++i) {
        const window = windows[i];
        if (!isMovable(window)) {
            continue;
        }

        const desktops = window.desktops;
        if (!desktops || desktops.length === 0) {
            continue;
        }

        let present = false;
        for (let j = 0; j < desktops.length; ++j) {
            if (desktops[j].id === from.id) {
                present = true;
                break;
            }
        }

        if (!present) {
            continue;
        }

        const remaining = [];
        let hasTarget = false;
        for (let k = 0; k < desktops.length; ++k) {
            if (desktops[k].id === to.id) {
                hasTarget = true;
            }
            if (desktops[k].id !== from.id) {
                remaining.push(desktops[k]);
            }
        }

        if (!hasTarget) {
            remaining.push(to);
        }

        window.desktops = remaining;
    }
}

function createDesktop() {
    const list = workspace.desktops;
    workspace.createDesktop(list.length, "");

    const created = workspace.desktops[workspace.desktops.length - 1];
    if (created) {
        workspace.currentDesktop = created;
    }
}

function deleteCurrentDesktop() {
    const list = workspace.desktops;
    if (list.length <= 1) {
        return;
    }

    const current = workspace.currentDesktop;
    const index = indexOfDesktop(current.id);
    if (index <= 0) {
        return;
    }

    const previousId = list[index - 1].id;
    const previous = list[index - 1];

    moveWindows(current, previous);
    workspace.currentDesktop = previous;
    workspace.removeDesktop(current);

    const restored = desktopById(previousId);
    if (restored) {
        workspace.currentDesktop = restored;
    }
}

registerShortcut(
    "New Virtual Desktop",
    "Create a new virtual desktop and switch to it",
    "Meta+Ctrl+Up",
    createDesktop
);

registerShortcut(
    "Delete Current Virtual Desktop",
    "Remove the current virtual desktop, moving its windows to the previous one",
    "Meta+Ctrl+Down",
    deleteCurrentDesktop
);
