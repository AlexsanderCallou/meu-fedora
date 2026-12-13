registerShortcut(
    "Quit Active Application",
    "Quit Active Application",
    "Meta+Ctrl+C",
    function () {
        const active = workspace.activeWindow;
        if (!active) {
            return;
        }

        const pid = active.pid;
        if (!pid) {
            return;
        }

        const windows = workspace.windowList();
        for (let i = 0; i < windows.length; ++i) {
            const window = windows[i];
            if (window.pid === pid && window.closeable) {
                window.closeWindow();
            }
        }
    }
);
