pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// Live Niri IPC bridge via `niri msg -j event-stream` and `niri msg action`.
Singleton {
    id: root

    property var workspaces: []
    property var windows: []
    property string focusedOutput: ""
    property int activeWorkspaceId: -1
    property int activeWorkspaceIdx: 1
    property string activeApp: ""

    function _updateDerivedFromWorkspaces(list) {
        const sorted = [...list].sort((a, b) => a.idx - b.idx);
        root.workspaces = sorted;
        for (let i = 0; i < sorted.length; i++) {
            const ws = sorted[i];
            if (ws.is_focused) {
                root.activeWorkspaceId = ws.id;
                root.activeWorkspaceIdx = ws.idx;
                if (ws.output) root.focusedOutput = ws.output;
                return;
            }
        }
        for (let i = 0; i < sorted.length; i++) {
            const ws = sorted[i];
            if (ws.is_active) {
                root.activeWorkspaceId = ws.id;
                root.activeWorkspaceIdx = ws.idx;
                if (ws.output) root.focusedOutput = ws.output;
                return;
            }
        }
    }

    function _updateDerivedFromWindows(list) {
        root.windows = list;
        for (let i = 0; i < list.length; i++) {
            if (list[i] && list[i].is_focused) {
                const raw = String(list[i].app_id || list[i].title || "");
                const shortName = raw.split(".").pop();
                root.activeApp = shortName ? shortName.charAt(0).toUpperCase() + shortName.slice(1) : "";
                return;
            }
        }
        root.activeApp = "";
    }

    function refreshWorkspaces() { if (!wsProc.running) wsProc.running = true; }
    function refreshWindows()    { if (!winProc.running) winProc.running = true; }

    function focusWorkspace(idx) {
        actionProc.command = ["niri", "msg", "action", "focus-workspace", String(idx)];
        actionProc.running = true;
    }

    function focusWorkspaceStep(dir) {
        actionProc.command = ["niri", "msg", "action", dir > 0 ? "focus-workspace-down" : "focus-workspace-up"];
        actionProc.running = true;
    }

    function quit() {
        actionProc.command = ["niri", "msg", "action", "quit", "--skip-confirmation"];
        actionProc.running = true;
    }

    Process { id: actionProc }

    Process {
        id: wsProc
        command: ["niri", "msg", "-j", "workspaces"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const arr = JSON.parse(this.text);
                    if (Array.isArray(arr)) root._updateDerivedFromWorkspaces(arr);
                } catch (e) {}
            }
        }
    }

    Process {
        id: winProc
        command: ["niri", "msg", "-j", "windows"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const arr = JSON.parse(this.text);
                    if (Array.isArray(arr)) root._updateDerivedFromWindows(arr);
                } catch (e) {}
            }
        }
    }

    Process {
        id: outProc
        command: ["niri", "msg", "-j", "focused-output"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const obj = JSON.parse(this.text);
                    if (obj && obj.name) root.focusedOutput = obj.name;
                } catch (e) {}
            }
        }
    }

    Process {
        id: eventStream
        command: ["niri", "msg", "-j", "event-stream"]
        running: true
        stdout: SplitParser {
            onRead: function (line) {
                try {
                    const ev = JSON.parse(line);
                    if (ev.WorkspacesChanged && Array.isArray(ev.WorkspacesChanged.workspaces)) {
                        root._updateDerivedFromWorkspaces(ev.WorkspacesChanged.workspaces);
                    } else if (ev.WorkspaceActivated) {
                        const actId = ev.WorkspaceActivated.id;
                        const focused = ev.WorkspaceActivated.focused;
                        let targetOut = "";
                        for (let i = 0; i < root.workspaces.length; i++) {
                            if (root.workspaces[i].id === actId) {
                                targetOut = root.workspaces[i].output || "";
                                break;
                            }
                        }
                        const updated = root.workspaces.map(ws => {
                            const copy = Object.assign({}, ws);
                            if (copy.id === actId) {
                                copy.is_active = true;
                                if (focused) copy.is_focused = true;
                            } else {
                                if (!targetOut || copy.output === targetOut) copy.is_active = false;
                                if (focused) copy.is_focused = false;
                            }
                            return copy;
                        });
                        root._updateDerivedFromWorkspaces(updated);
                        root.refreshWorkspaces();
                    } else if (ev.WindowsChanged && Array.isArray(ev.WindowsChanged.windows)) {
                        root._updateDerivedFromWindows(ev.WindowsChanged.windows);
                    } else if (ev.WindowFocusChanged || ev.WindowOpenedOrChanged || ev.WindowClosed) {
                        root.refreshWindows();
                    }
                } catch (e) {}
            }
        }
        onExited: restartStream.restart()
    }

    Timer {
        id: restartStream
        interval: 2000
        onTriggered: eventStream.running = true
    }

    Component.onCompleted: {
        wsProc.running = true;
        winProc.running = true;
        outProc.running = true;
    }
}
