import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Bluetooth
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire
import Quickshell.Services.SystemTray
import Quickshell.Services.UPower
import QtQuick
import QtQuick.Shapes
import QtQuick.Layouts

Scope {
    id: root

    // ─── Appearance & Geometry ───
    readonly property int barH: 32
    readonly property int sideMargin: 16
    readonly property int flare: 13
    readonly property int roundMax: 24
    readonly property real kArc: 0.5523
    readonly property string fontMono: "JetBrains Mono Nerd Font"
    readonly property string fontUI: "Adwaita Sans"

    property bool open: false
    property bool trayOpen: false
    property bool notchHovered: false
    property bool pokeOnBar: true
    property bool mediaOnBar: false
    property bool caffeine: false
    property bool shown: true

    // ─── Bluetooth ───
    readonly property var btAdapter: Bluetooth.defaultAdapter
    readonly property bool btOn: btAdapter ? btAdapter.enabled : false
    readonly property string btLabel: {
        if (!btOn) return "Bluetooth";
        const devs = Bluetooth.devices ? Bluetooth.devices.values : [];
        for (let i = 0; i < devs.length; i++)
            if (devs[i] && devs[i].connected) return devs[i].name || "Connected";
        return "Bluetooth";
    }
    function toggleBt() {
        if (btAdapter) btAdapter.enabled = !btAdapter.enabled;
    }

    readonly property int restW: pokeOnBar ? 140 : 110
    readonly property int openW: 440
    readonly property int openH: 456
    readonly property int notchW: open ? openW : ((notchHovered && mediaPlaying) ? 350 : ((mediaOnBar && mediaPlaying) ? 300 : (notchHovered ? 260 : (pomoSecs > 0 ? (pokeOnBar ? 196 : 168) : restW))))
    readonly property int notchH: open ? openH : barH
    readonly property int maxH: openH + 20

    // ─── Clock ───
    property var now: new Date()
    Timer { interval: 1000; running: true; repeat: true; onTriggered: root.now = new Date() }

    // ─── Pomodoro Focus Timer ───
    property int pomoMinutes: 25
    property int pomoSecs: 0
    property bool pomoRunning: false
    property bool pomoBreak: false
    function stepPomo(delta) {
        if (pomoSecs > 0 || pomoBreak) return;
        pomoMinutes = Math.max(5, Math.min(60, pomoMinutes + delta));
    }
    function formatPomo(s) {
        const m = Math.floor(s / 60);
        const sec = s % 60;
        return (m < 10 ? "0" : "") + m + ":" + (sec < 10 ? "0" : "") + sec;
    }
    function togglePomo() {
        if (pomoSecs <= 0) {
            pomoSecs = (pomoBreak ? 5 : pomoMinutes) * 60;
            pomoRunning = true;
        } else {
            pomoRunning = !pomoRunning;
        }
    }
    function resetPomo() {
        pomoRunning = false;
        pomoSecs = 0;
        pomoBreak = false;
    }
    Timer {
        interval: 1000
        running: root.pomoRunning && root.pomoSecs > 0
        repeat: true
        onTriggered: {
            root.pomoSecs -= 1;
            if (root.pomoSecs <= 0) {
                root.pomoRunning = false;
                const msg = root.pomoBreak ? "Break finished — ready to focus!" : (root.pomoMinutes + "m focus complete — take a 5m break!");
                Quickshell.execDetached(["notify-send", "-a", "Pomodoro", "Timer Done", msg]);
                root.pomoBreak = !root.pomoBreak;
            }
        }
    }

    // ─── Random Pixel Pokémon Buddy ───
    readonly property var pokeList: [
        "gengar", "eevee", "pikachu", "mudkip", "snorlax", "umbreon",
        "charizard", "lucario", "gardevoir", "rayquaza", "bulbasaur",
        "squirtle", "charmander", "jigglypuff", "mew", "ditto",
        "mimikyu", "rowlet", "greninja", "dragonite", "gyarados",
        "scyther", "absol", "espeon", "sylveon", "vaporeon",
        "tyranitar", "metagross", "blaziken", "togepi"
    ]
    property int pokeIdx: Math.floor(Math.random() * pokeList.length)
    readonly property string pokeName: pokeList[pokeIdx]
    function randomPoke() {
        let next = Math.floor(Math.random() * pokeList.length);
        if (next === pokeIdx && pokeList.length > 1)
            next = (next + 1) % pokeList.length;
        pokeIdx = next;
    }

    // ─── Media (MPRIS) ───
    readonly property var player: {
        const ps = Mpris.players ? Mpris.players.values : [];
        for (let i = 0; i < ps.length; i++)
            if (ps[i] && ps[i].playbackState === MprisPlaybackState.Playing) return ps[i];
        return ps.length > 0 ? ps[0] : null;
    }
    readonly property bool mediaPlaying: player && player.playbackState === MprisPlaybackState.Playing
    readonly property string mediaTrack: (player && player.trackTitle) ? String(player.trackTitle) : ""

    // ─── Battery (UPower) ───
    readonly property var bat: UPower.displayDevice
    readonly property int batPct: (bat && bat.ready && bat.isLaptopBattery) ? Math.round(bat.percentage * 100) : -1
    readonly property bool batCharging: bat ? (bat.state === UPowerDeviceState.Charging || bat.state === UPowerDeviceState.FullyCharged) : false

    // ─── Audio (Pipewire) ───
    PwObjectTracker { objects: [Pipewire.defaultAudioSink] }
    readonly property var sink: Pipewire.defaultAudioSink
    readonly property int vol: (sink && sink.audio) ? Math.round(sink.audio.volume * 100) : 0
    readonly property bool muted: (sink && sink.audio) ? sink.audio.muted : false

    function setVolume(pct) {
        if (!sink || !sink.audio) return;
        sink.audio.muted = false;
        sink.audio.volume = Math.max(0, Math.min(1, pct / 100));
    }

    function toggleMute() {
        if (sink && sink.audio) sink.audio.muted = !sink.audio.muted;
    }

    // ─── Brightness ───
    property int bright: 75
    Process {
        id: brightRead
        command: ["sh", "-c", "brightnessctl -m 2>/dev/null | cut -d, -f4 | tr -d '%'"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                const v = parseInt(this.text.trim(), 10);
                if (!isNaN(v)) root.bright = v;
            }
        }
    }
    function setBrightness(pct) {
        const clamped = Math.max(5, Math.min(100, Math.round(pct)));
        root.bright = clamped;
        Quickshell.execDetached(["brightnessctl", "set", clamped + "%"]);
    }

    // ─── IPC ───
    IpcHandler {
        target: "notch"
        function toggle(): void { root.open = !root.open; }
        function control(): void { root.open = !root.open; }
        function close(): void { root.open = false; }
        function bar(): void { root.open = false; root.shown = !root.shown; }
        function media(): void { root.mediaOnBar = !root.mediaOnBar; }
        function hide(): void { root.open = false; root.shown = false; }
        function show(): void { root.shown = true; }
        function launcher(): void {
            root.open = false;
            Quickshell.execDetached(["noctalia", "msg", "panel-toggle", "launcher"]);
        }
    }

    // ─── Live Window per Monitor ───
    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: win
            required property var modelData
            screen: modelData

            readonly property bool primary: (Niri.focusedOutput === "" && modelData === Quickshell.screens[0])
                || modelData.name === Niri.focusedOutput

            visible: root.shown
            anchors { top: true; left: true; right: true }
            implicitHeight: win.primary ? root.maxH + 20 : root.barH + 20
            exclusiveZone: root.barH
            color: "transparent"

            WlrLayershell.layer: (root.open && win.primary) ? WlrLayer.Overlay : WlrLayer.Top
            WlrLayershell.namespace: "quickshell:bar"
            WlrLayershell.keyboardFocus: (root.open && win.primary) ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

            mask: shellRegion
            Region {
                id: shellRegion
                item: notch
                Region { item: leftGroup; intersection: Intersection.Combine }
                Region { item: rightGroup; intersection: Intersection.Combine }
                Region {
                    intersection: Intersection.Combine
                    x: Math.floor(trayPopup.x); y: Math.floor(trayPopup.y)
                    width: root.trayOpen ? Math.ceil(trayPopup.width) : 0
                    height: root.trayOpen ? Math.ceil(trayPopup.height) : 0
                }
            }

            // Click-outside backdrop to close unfolded notch
            PanelWindow {
                screen: win.modelData
                visible: root.open && win.primary
                anchors { top: true; bottom: true; left: true; right: true }
                exclusiveZone: -1
                color: "transparent"
                WlrLayershell.layer: WlrLayer.Top
                WlrLayershell.namespace: "quickshell:dismiss"
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
                MouseArea {
                    anchors.fill: parent
                    onClicked: root.open = false
                }
            }

            IdleInhibitor { window: win; enabled: root.caffeine && win.primary }

            Item {
                id: surface
                width: parent.width
                height: root.maxH
                focus: root.open && win.primary
                Keys.onEscapePressed: function (e) { root.open = false; e.accepted = true; }

                // ══════════════ LEFT: WORKSPACES + APP ══════════════
                RowLayout {
                    id: leftGroup
                    anchors { left: parent.left; leftMargin: root.sideMargin; top: parent.top }
                    height: root.barH
                    spacing: 10

                    // Fluid workspace dots (liquid.v5.frag.qsb)
                    Item {
                        id: wsGroup
                        readonly property int pad: 6
                        property int hovered: -1
                        Layout.preferredWidth: wsRow.width + pad * 2
                        Layout.preferredHeight: root.barH
                        visible: wsRepeater.count > 0

                        property bool wheelReady: true
                        Timer { id: wsWheelTimer; interval: 120; onTriggered: wsGroup.wheelReady = true }
                        MouseArea {
                            anchors.fill: parent
                            acceptedButtons: Qt.NoButton
                            onWheel: (wheel) => {
                                if (!wsGroup.wheelReady) return;
                                const dy = wheel.angleDelta.y;
                                if (dy === 0) return;
                                wsGroup.wheelReady = false;
                                wsWheelTimer.restart();
                                Niri.focusWorkspaceStep(dy > 0 ? -1 : 1);
                            }
                        }

                        Row {
                            id: wsRow
                            x: wsGroup.pad
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 12

                            Repeater {
                                id: wsRepeater
                                model: ScriptModel {
                                    id: wsModel
                                    values: {
                                        const all = Niri.workspaces || [];
                                        const mine = all.filter(ws => ws.output === win.modelData.name);
                                        return mine.length > 0 ? mine : all;
                                    }
                                }
                                Item {
                                    id: dot
                                    required property var modelData
                                    required property int index
                                    width: 8
                                    height: 8
                                    anchors.verticalCenter: parent.verticalCenter

                                    MouseArea {
                                        anchors.fill: parent
                                        anchors.margins: -5
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: Niri.focusWorkspace(dot.modelData.idx)
                                        onContainsMouseChanged: wsGroup.hovered = containsMouse ? dot.index : -1
                                    }
                                }
                            }
                        }

                        Item {
                            id: worm
                            readonly property int activeIndex: {
                                const list = wsModel.values || [];
                                for (let i = 0; i < list.length; i++)
                                    if (list[i] && list[i].is_active) return i;
                                return -1;
                            }
                            readonly property real target: activeIndex >= 0 ? (activeIndex * (8 + wsRow.spacing) + 4) : -1
                            property real lead: target
                            property real trail: target
                            readonly property bool live: activeIndex >= 0
                            Behavior on lead  { enabled: worm.live; NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                            Behavior on trail { enabled: worm.live; NumberAnimation { duration: 290; easing.type: Easing.OutCubic } }
                            readonly property real lo: Math.min(lead, trail)
                            readonly property real hi: Math.max(lead, trail)
                            readonly property real span: hi - lo
                            readonly property real pillW: 20 + span
                            readonly property real pillH: Math.max(4.5, 8 - span * 0.08)
                            x: wsGroup.pad + (lo + hi) / 2 - pillW / 2
                            y: (wsGroup.height - pillH) / 2
                            width: pillW
                            height: pillH
                        }

                        ShaderEffect {
                            readonly property real m: 12
                            anchors { fill: parent; margins: -m }
                            fragmentShader: Qt.resolvedUrl("shaders/liquid.v5.frag.qsb")
                            property real count: wsRepeater.count
                            property real stepX: 8 + wsRow.spacing
                            property real first: m + wsGroup.pad + 4
                            property real dotR: 4
                            property real pillR: Math.max(0.5, worm.height / 2)
                            property real pillA: m + worm.x + pillR
                            property real pillB: m + worm.x + worm.width - pillR
                            property real hasPill: worm.live ? 1 : 0
                            property real hoverIdx: wsGroup.hovered
                            property real k: 4.5
                            property real w: width
                            property real h: height
                            property color dotColor: Colors.dim
                            property color pillColor: Colors.accent
                        }
                    }
                }

                // ══════════════ RIGHT: CLEAN STATUS GLYPHS + TRAY DROPDOWN ══════════════
                RowLayout {
                    id: rightGroup
                    anchors { right: parent.right; rightMargin: root.sideMargin; top: parent.top }
                    height: root.barH
                    spacing: 16

                    // Tray Dropdown Toggle (only shown when tray apps exist)
                    Text {
                        visible: SystemTray.items && SystemTray.items.values.length > 0
                        text: root.trayOpen ? "󰅃" : "󰅀"
                        color: root.trayOpen ? Colors.accent : Colors.fg
                        font.family: root.fontMono
                        font.pixelSize: 15
                        opacity: maTrayToggle.containsMouse || root.trayOpen ? 1.0 : 0.78
                        MouseArea {
                            id: maTrayToggle
                            anchors.fill: parent; anchors.margins: -4
                            hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: root.trayOpen = !root.trayOpen
                        }
                    }

                    // Network (Left-click: Noctalia Wi-Fi/Network, Right-click: nm-connection-editor)
                    Text {
                        text: "󰤨"
                        color: Colors.fg
                        font.family: root.fontMono
                        font.pixelSize: 15
                        opacity: maNet.containsMouse ? 1.0 : 0.78
                        MouseArea {
                            id: maNet
                            anchors.fill: parent; anchors.margins: -4
                            hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            onClicked: (mouse) => {
                                if (mouse.button === Qt.RightButton)
                                    Quickshell.execDetached(["nm-connection-editor"]);
                                else
                                    Quickshell.execDetached(["noctalia", "msg", "panel-toggle", "control-center", "network"]);
                            }
                        }
                    }

                    // Volume (Scroll: adjust, Right-click: mute, Left-click: open notch sliders, Hover: show %)
                    Item {
                        Layout.preferredWidth: volRow.implicitWidth
                        Layout.preferredHeight: volRow.implicitHeight
                        Layout.alignment: Qt.AlignVCenter
                        RowLayout {
                            id: volRow
                            spacing: 4
                            Text {
                                text: root.muted ? "󰖁" : (root.vol > 60 ? "󰕾" : (root.vol > 20 ? "󰖀" : "󰕿"))
                                color: root.muted ? Colors.crit : Colors.fg
                                font.family: root.fontMono
                                font.pixelSize: 15
                                opacity: maVol.containsMouse || root.muted ? 1.0 : 0.78
                            }
                            Rectangle {
                                visible: maVol.containsMouse
                                Layout.preferredWidth: volTxt.implicitWidth + 10
                                Layout.preferredHeight: 20
                                Layout.alignment: Qt.AlignVCenter
                                radius: 8
                                color: Colors.bg
                                border.width: 1; border.color: Colors.hairline
                                Text {
                                    id: volTxt
                                    anchors.centerIn: parent
                                    text: root.muted ? "Mute" : (root.vol + "%")
                                    color: root.muted ? Colors.crit : Colors.fg
                                    font.family: root.fontUI
                                    font.pixelSize: 12
                                    font.weight: Font.DemiBold
                                }
                            }
                        }
                        MouseArea {
                            id: maVol
                            anchors.fill: parent; anchors.margins: -4
                            hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            onClicked: (mouse) => {
                                if (mouse.button === Qt.RightButton) root.toggleMute();
                                else root.open = !root.open;
                            }
                            onWheel: (wheel) => {
                                root.setVolume(root.vol + (wheel.angleDelta.y > 0 ? 5 : -5));
                            }
                        }
                    }

                    // Battery (Click: open notch, Right-click: cycle power profile)
                    Item {
                        visible: root.batPct >= 0
                        Layout.preferredWidth: batRow.implicitWidth
                        Layout.preferredHeight: batRow.implicitHeight
                        Layout.alignment: Qt.AlignVCenter
                        RowLayout {
                            id: batRow
                            spacing: 4
                            Text {
                                text: root.batCharging ? "󰂄" : (root.batPct > 60 ? "󰁿" : (root.batPct > 25 ? "󰁼" : "󰁺"))
                                color: root.batCharging ? Colors.ok : (root.batPct <= 20 ? Colors.crit : Colors.fg)
                                font.family: root.fontMono
                                font.pixelSize: 15
                                opacity: maBat.containsMouse || root.batCharging || root.batPct <= 20 ? 1.0 : 0.85
                            }
                            Rectangle {
                                visible: maBat.containsMouse
                                Layout.preferredWidth: batTxt.implicitWidth + 10
                                Layout.preferredHeight: 20
                                Layout.alignment: Qt.AlignVCenter
                                radius: 8
                                color: Colors.bg
                                border.width: 1; border.color: Colors.hairline
                                Text {
                                    id: batTxt
                                    anchors.centerIn: parent
                                    text: root.batPct + "%"
                                    color: root.batCharging ? Colors.ok : (root.batPct <= 20 ? Colors.crit : Colors.fg)
                                    font.family: root.fontUI
                                    font.pixelSize: 12
                                    font.weight: Font.DemiBold
                                }
                            }
                        }
                        MouseArea {
                            id: maBat
                            anchors.fill: parent; anchors.margins: -4
                            hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            onClicked: (mouse) => {
                                if (mouse.button === Qt.RightButton)
                                    Quickshell.execDetached(["noctalia", "msg", "power-cycle"]);
                                else
                                    root.open = !root.open;
                            }
                        }
                    }

                    // Power / Notch toggle
                    Text {
                        text: "󰐥"
                        color: Colors.accent
                        font.family: root.fontMono
                        font.pixelSize: 15
                        opacity: maPwr.containsMouse ? 1.0 : 0.85
                        MouseArea {
                            id: maPwr
                            anchors.fill: parent; anchors.margins: -4
                            hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: root.open = !root.open
                        }
                    }
                }

                // Tray Dropdown Popup
                Rectangle {
                    id: trayPopup
                    visible: root.trayOpen && SystemTray.items && SystemTray.items.values.length > 0
                    anchors { right: rightGroup.right; top: rightGroup.bottom; topMargin: 6 }
                    width: trayPopupRow.implicitWidth + 20
                    height: 36
                    radius: 12
                    color: Colors.bg
                    border.width: 1
                    border.color: Colors.hairline

                    RowLayout {
                        id: trayPopupRow
                        anchors.centerIn: parent
                        spacing: 12
                        Repeater {
                            model: SystemTray.items
                            Item {
                                id: trayItem
                                required property var modelData
                                Layout.preferredWidth: 18
                                Layout.preferredHeight: 18
                                opacity: maTray.containsMouse ? 1.0 : 0.85

                                Image {
                                    anchors.fill: parent
                                    source: trayItem.modelData.icon
                                    sourceSize: Qt.size(18, 18)
                                    fillMode: Image.PreserveAspectFit
                                    smooth: true
                                }

                                QsMenuAnchor {
                                    id: menuAnchor
                                    menu: trayItem.modelData.menu
                                    anchor.item: trayItem
                                    anchor.edges: Edges.Bottom
                                }

                                MouseArea {
                                    id: maTray
                                    anchors.fill: parent
                                    anchors.margins: -4
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                                    onClicked: (mouse) => {
                                        if (mouse.button === Qt.RightButton || (mouse.button === Qt.LeftButton && trayItem.modelData.onlyMenu)) {
                                            if (trayItem.modelData.hasMenu) menuAnchor.open();
                                        } else if (mouse.button === Qt.MiddleButton) {
                                            trayItem.modelData.secondaryActivate();
                                        } else {
                                            trayItem.modelData.activate();
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // ══════════════ CENTER: THE NOTCH / ISLAND ══════════════
                Item {
                    id: notch
                    readonly property real f: root.flare
                    property real bw: win.primary ? root.notchW : root.restW
                    property real bh: win.primary ? root.notchH : root.barH
                    readonly property real r: Math.min(root.roundMax, bw / 2, bh / 2)

                    width: bw + f * 2
                    height: bh
                    y: 0
                    anchors.horizontalCenter: parent.horizontalCenter

                    Behavior on bw { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                    Behavior on bh { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }

                    Shape {
                        anchors.fill: parent
                        preferredRendererType: Shape.CurveRenderer
                        ShapePath {
                            strokeWidth: 0
                            fillColor: Colors.bg
                            startX: 0; startY: 0
                            PathLine { x: notch.width; y: 0 }
                            PathCubic {
                                control1X: notch.width - notch.f * (1 - root.kArc); control1Y: 0
                                control2X: notch.width - notch.f; control2Y: notch.f * (1 - root.kArc)
                                x: notch.width - notch.f; y: notch.f
                            }
                            PathLine { x: notch.width - notch.f; y: notch.height - notch.r }
                            PathCubic {
                                control1X: notch.width - notch.f; control1Y: notch.height - notch.r * (1 - root.kArc)
                                control2X: notch.width - notch.f - notch.r * (1 - root.kArc); control2Y: notch.height
                                x: notch.width - notch.f - notch.r; y: notch.height
                            }
                            PathLine { x: notch.f + notch.r; y: notch.height }
                            PathCubic {
                                control1X: notch.f + notch.r * (1 - root.kArc); control1Y: notch.height
                                control2X: notch.f; control2Y: notch.height - notch.r * (1 - root.kArc)
                                x: notch.f; y: notch.height - notch.r
                            }
                            PathLine { x: notch.f; y: notch.f }
                            PathCubic {
                                control1X: notch.f; control1Y: notch.f * (1 - root.kArc)
                                control2X: notch.f * (1 - root.kArc); control2Y: 0
                                x: 0; y: 0
                            }
                        }
                    }

                    // Resting view (clock + optional pokemon + hover date + media flash)
                    Item {
                        anchors {
                            left: parent.left; right: parent.right
                            leftMargin: notch.f + 12; rightMargin: notch.f + 12
                            top: parent.top
                        }
                        height: root.barH
                        visible: !root.open || !win.primary

                        readonly property bool showMediaRest: (root.notchHovered || root.mediaOnBar) && root.mediaPlaying && root.mediaTrack.length > 0

                        RowLayout {
                            anchors.centerIn: parent
                            spacing: 8

                            // Media thumbnail when hovering/flashing active playback
                            Rectangle {
                                visible: parent.parent.showMediaRest
                                Layout.preferredWidth: 20; Layout.preferredHeight: 20
                                Layout.alignment: Qt.AlignVCenter
                                radius: 5
                                color: Colors.fill1
                                clip: true
                                Image {
                                    anchors.fill: parent
                                    source: (root.player && root.player.trackArtUrl) ? root.player.trackArtUrl : ""
                                    fillMode: Image.PreserveAspectCrop
                                    visible: source !== ""
                                }
                                Text {
                                    anchors.centerIn: parent
                                    visible: !(root.player && root.player.trackArtUrl)
                                    text: "󰎈"
                                    color: Colors.accent
                                    font.family: root.fontMono; font.pixelSize: 12
                                }
                            }

                            AnimatedImage {
                                visible: root.pokeOnBar && !parent.parent.showMediaRest
                                Layout.preferredWidth: 28; Layout.preferredHeight: 28
                                Layout.alignment: Qt.AlignVCenter
                                fillMode: Image.PreserveAspectFit
                                smooth: false
                                playing: visible
                                source: "https://play.pokemonshowdown.com/sprites/ani/" + root.pokeName + ".gif"
                            }

                            Text {
                                Layout.alignment: Qt.AlignVCenter
                                Layout.maximumWidth: notch.bw - 32 - (parent.parent.showMediaRest ? 52 : (root.pokeOnBar ? 36 : 0))
                                horizontalAlignment: Text.AlignHCenter
                                text: {
                                    const time = Qt.formatTime(root.now, "HH:mm");
                                    const date = Qt.formatDateTime(root.now, "ddd, MMM d");
                                    if (root.notchHovered && root.mediaPlaying && root.mediaTrack.length > 0)
                                        return time + "  ·  " + date + "  ·  " + root.mediaTrack;
                                    if (root.mediaOnBar && root.mediaPlaying && root.mediaTrack.length > 0)
                                        return time + "  ·  " + root.mediaTrack;
                                    if (root.notchHovered)
                                        return time + "  ·  " + date;
                                    if (root.pomoSecs > 0)
                                        return time + "  ·  " + root.formatPomo(root.pomoSecs);
                                    return time;
                                }
                                color: Colors.fg
                                font.family: root.fontUI
                                font.pixelSize: 13
                                font.weight: Font.DemiBold
                                elide: Text.ElideRight
                            }

                            // Mini dancing visualizer bars
                            Row {
                                visible: parent.parent.showMediaRest
                                Layout.alignment: Qt.AlignVCenter
                                spacing: 2
                                Repeater {
                                    model: [
                                        { lo: 4, hi: 13, dur: 260 },
                                        { lo: 6, hi: 15, dur: 190 },
                                        { lo: 3, hi: 12, dur: 310 },
                                        { lo: 5, hi: 14, dur: 230 }
                                    ]
                                    Rectangle {
                                        required property var modelData
                                        width: 2.5
                                        height: modelData.lo
                                        radius: 1.25
                                        color: Colors.accent
                                        anchors.verticalCenter: parent.verticalCenter
                                        SequentialAnimation on height {
                                            running: parent.visible && root.mediaPlaying
                                            loops: Animation.Infinite
                                            NumberAnimation { to: modelData.hi; duration: modelData.dur; easing.type: Easing.InOutSine }
                                            NumberAnimation { to: modelData.lo; duration: modelData.dur; easing.type: Easing.InOutSine }
                                        }
                                    }
                                }
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            cursorShape: Qt.PointingHandCursor
                            onContainsMouseChanged: root.notchHovered = containsMouse
                            onClicked: (mouse) => {
                                if (mouse.button === Qt.RightButton)
                                    Quickshell.execDetached(["noctalia", "msg", "panel-toggle", "control-center"]);
                                else
                                    root.open = true;
                            }
                        }
                    }

                    // Unfolded Notch Panel (Control Hub)
                    ColumnLayout {
                        anchors {
                            fill: parent
                            leftMargin: notch.f + 20; rightMargin: notch.f + 20
                            topMargin: 16; bottomMargin: 18
                        }
                        visible: root.open && win.primary
                        opacity: visible ? 1 : 0
                        spacing: 14

                        // Header: Clock + Date + Pokémon Buddy
                        RowLayout {
                            Layout.fillWidth: true
                            Text {
                                text: Qt.formatDateTime(root.now, "HH:mm")
                                color: Colors.fg
                                font.family: root.fontUI
                                font.pixelSize: 22
                                font.weight: Font.Bold
                            }
                            Text {
                                text: Qt.formatDateTime(root.now, "ddd, MMM d")
                                color: Colors.dim
                                font.family: root.fontUI
                                font.pixelSize: 12
                                Layout.leftMargin: 6
                            }
                            Item { Layout.fillWidth: true }

                            // Animated Pokémon buddy + random roll button
                            RowLayout {
                                spacing: 6
                                Item {
                                    Layout.preferredWidth: 36; Layout.preferredHeight: 36
                                    AnimatedImage {
                                        id: pokeSprite
                                        anchors.centerIn: parent
                                        width: 36; height: 36
                                        fillMode: Image.PreserveAspectFit
                                        smooth: false
                                        playing: true
                                        source: "https://play.pokemonshowdown.com/sprites/ani/" + root.pokeName + ".gif"
                                        SequentialAnimation {
                                            id: pokeHop
                                            NumberAnimation { target: pokeSprite; property: "anchors.verticalCenterOffset"; to: -6; duration: 90; easing.type: Easing.OutQuad }
                                            NumberAnimation { target: pokeSprite; property: "anchors.verticalCenterOffset"; to: 0; duration: 140; easing.type: Easing.OutBounce }
                                        }
                                    }
                                    MouseArea {
                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        onClicked: { pokeHop.restart(); root.randomPoke(); }
                                    }
                                }
                                Rectangle {
                                    height: 24
                                    Layout.preferredWidth: pokeLabelRow.implicitWidth + 16
                                    radius: 12
                                    color: maPokeBtn.containsMouse ? Colors.fill1 : Colors.fill2
                                    RowLayout {
                                        id: pokeLabelRow
                                        anchors.centerIn: parent
                                        spacing: 5
                                        Text {
                                            text: root.pokeName.charAt(0).toUpperCase() + root.pokeName.slice(1)
                                            color: Colors.accent
                                            font.family: root.fontUI; font.pixelSize: 11; font.weight: Font.Medium
                                        }
                                        Text {
                                            text: "󰒝"
                                            color: Colors.dim
                                            font.family: root.fontMono; font.pixelSize: 12
                                        }
                                    }
                                    MouseArea {
                                        id: maPokeBtn
                                        anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onClicked: { pokeHop.restart(); root.randomPoke(); }
                                    }
                                }
                                Rectangle {
                                    width: 24; height: 24; radius: 12
                                    color: root.pokeOnBar ? Colors.accent : (maPin.containsMouse ? Colors.fill1 : Colors.fill2)
                                    Text {
                                        anchors.centerIn: parent
                                        text: "󰐃"
                                        color: root.pokeOnBar ? Colors.bg : Colors.dim
                                        font.family: root.fontMono; font.pixelSize: 12
                                    }
                                    MouseArea {
                                        id: maPin
                                        anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onClicked: root.pokeOnBar = !root.pokeOnBar
                                    }
                                }
                            }
                        }

                        // Media Card
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 68
                            radius: 14
                            color: Colors.fill3
                            border.width: 1; border.color: Colors.hairline

                            RowLayout {
                                anchors { fill: parent; margins: 10 }
                                spacing: 12

                                Rectangle {
                                    width: 46; height: 46; radius: 10
                                    color: Colors.fill1
                                    clip: true
                                    Image {
                                        anchors.fill: parent
                                        source: (root.player && root.player.trackArtUrl) ? root.player.trackArtUrl : ""
                                        fillMode: Image.PreserveAspectCrop
                                        visible: source !== ""
                                    }
                                    Text {
                                        anchors.centerIn: parent
                                        visible: !(root.player && root.player.trackArtUrl)
                                        text: "󰎈"
                                        color: Colors.dim
                                        font.family: root.fontMono
                                        font.pixelSize: 20
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2
                                    Text {
                                        Layout.fillWidth: true
                                        text: (root.player && root.player.trackTitle) ? root.player.trackTitle : "Nothing playing"
                                        color: Colors.fg
                                        font.family: root.fontUI; font.pixelSize: 13; font.weight: Font.DemiBold
                                        elide: Text.ElideRight
                                    }
                                    Text {
                                        Layout.fillWidth: true
                                        text: (root.player && root.player.trackArtist) ? root.player.trackArtist : "MPRIS idle"
                                        color: Colors.dim
                                        font.family: root.fontUI; font.pixelSize: 11
                                        elide: Text.ElideRight
                                    }
                                }

                                RowLayout {
                                    spacing: 6
                                    Text {
                                        text: "󰒮"; color: Colors.fg; font.family: root.fontMono; font.pixelSize: 16
                                        MouseArea {
                                            anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor
                                            onClicked: if (root.player && root.player.canGoPrevious) root.player.previous()
                                        }
                                    }
                                    Rectangle {
                                        width: 30; height: 30; radius: 15; color: Colors.accent
                                        Text {
                                            anchors.centerIn: parent
                                            text: root.mediaPlaying ? "󰏤" : "󰐊"
                                            color: Colors.bg
                                            font.family: root.fontMono; font.pixelSize: 16
                                        }
                                        MouseArea {
                                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                            onClicked: if (root.player && root.player.canTogglePlaying) root.player.togglePlaying()
                                        }
                                    }
                                    Text {
                                        text: "󰒭"; color: Colors.fg; font.family: root.fontMono; font.pixelSize: 16
                                        MouseArea {
                                            anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor
                                            onClicked: if (root.player && root.player.canGoNext) root.player.next()
                                        }
                                    }
                                    Rectangle {
                                        width: 24; height: 24; radius: 12
                                        color: root.mediaOnBar ? Colors.accent : (maMediaPin.containsMouse ? Colors.fill1 : Colors.fill2)
                                        Text {
                                            anchors.centerIn: parent
                                            text: "󰐃"
                                            color: root.mediaOnBar ? Colors.bg : Colors.dim
                                            font.family: root.fontMono; font.pixelSize: 12
                                        }
                                        MouseArea {
                                            id: maMediaPin
                                            anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                            onClicked: root.mediaOnBar = !root.mediaOnBar
                                        }
                                    }
                                }
                            }
                        }

                        // Volume & Brightness Sliders
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            // Volume slider
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 10
                                Text {
                                    text: root.muted ? "󰖁" : "󰕾"
                                    color: root.muted ? Colors.crit : Colors.accent
                                    font.family: root.fontMono; font.pixelSize: 15
                                    MouseArea {
                                        anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor
                                        onClicked: root.toggleMute()
                                    }
                                }
                                Item {
                                    Layout.fillWidth: true; height: 18
                                    Rectangle {
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: parent.width; height: 5; radius: 2.5
                                        color: Colors.fill1
                                        Rectangle {
                                            width: parent.width * Math.min(1, root.vol / 100)
                                            height: parent.height; radius: 2.5
                                            color: root.muted ? Colors.dim : Colors.accent
                                        }
                                    }
                                    MouseArea {
                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        onPressed: (m) => root.setVolume(Math.round(m.x / width * 100))
                                        onPositionChanged: (m) => { if (pressed) root.setVolume(Math.round(m.x / width * 100)); }
                                    }
                                }
                                Text {
                                    text: root.vol + "%"
                                    color: Colors.dim
                                    font.family: root.fontUI; font.pixelSize: 11
                                    Layout.preferredWidth: 32; horizontalAlignment: Text.AlignRight
                                }
                            }

                            // Brightness slider
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 10
                                Text {
                                    text: "󰃠"
                                    color: Colors.accent
                                    font.family: root.fontMono; font.pixelSize: 15
                                }
                                Item {
                                    Layout.fillWidth: true; height: 18
                                    Rectangle {
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: parent.width; height: 5; radius: 2.5
                                        color: Colors.fill1
                                        Rectangle {
                                            width: parent.width * Math.min(1, root.bright / 100)
                                            height: parent.height; radius: 2.5
                                            color: Colors.accent
                                        }
                                    }
                                    MouseArea {
                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        onPressed: (m) => root.setBrightness(m.x / width * 100)
                                        onPositionChanged: (m) => { if (pressed) root.setBrightness(m.x / width * 100); }
                                    }
                                }
                                Text {
                                    text: root.bright + "%"
                                    color: Colors.dim
                                    font.family: root.fontUI; font.pixelSize: 11
                                    Layout.preferredWidth: 32; horizontalAlignment: Text.AlignRight
                                }
                            }
                        }

                        // Quick Action Grid (Niri + Noctalia Native)
                        GridLayout {
                            Layout.fillWidth: true
                            columns: 3
                            rowSpacing: 8
                            columnSpacing: 8

                            Repeater {
                                model: [
                                    { icon: "󰍉", label: "Launcher",    active: false, action: () => { root.open = false; Quickshell.execDetached(["noctalia", "msg", "panel-toggle", "launcher"]); } },
                                    { icon: "󰒓", label: "Controls",    active: false, action: () => { root.open = false; Quickshell.execDetached(["noctalia", "msg", "panel-toggle", "control-center"]); } },
                                    { icon: "󰸉", label: "Wallpaper",   active: false, action: () => { root.open = false; Quickshell.execDetached(["noctalia", "msg", "wallpaper-random"]); } },
                                    { icon: "󰅶", label: "Caffeine",    active: root.caffeine, action: () => { root.caffeine = !root.caffeine; }, rightAction: () => {} },
                                    { icon: root.btOn ? "󰂯" : "󰂲", label: root.btLabel, active: root.btOn, action: () => { root.toggleBt(); }, rightAction: () => { root.open = false; Quickshell.execDetached(["noctalia", "msg", "panel-toggle", "control-center", "bluetooth"]); } },
                                    { icon: "󰌾", label: "Lock",        active: false, action: () => { root.open = false; Quickshell.execDetached(["noctalia", "msg", "session", "lock"]); }, rightAction: () => {} }
                                ]
                                Rectangle {
                                    required property var modelData
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 46
                                    radius: 12
                                    color: modelData.active ? Colors.accent : Colors.fill3
                                    border.width: 1; border.color: modelData.active ? Colors.accent : Colors.hairline

                                    RowLayout {
                                        anchors { fill: parent; leftMargin: 12; rightMargin: 10 }
                                        spacing: 8
                                        Text {
                                            text: modelData.icon
                                            color: modelData.active ? Colors.bg : Colors.fg
                                            font.family: root.fontMono; font.pixelSize: 15
                                        }
                                        Text {
                                            text: modelData.label
                                            color: modelData.active ? Colors.bg : Colors.fg
                                            font.family: root.fontUI; font.pixelSize: 12; font.weight: Font.Medium
                                            elide: Text.ElideRight; Layout.fillWidth: true
                                        }
                                    }

                                    MouseArea {
                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                                        onClicked: (mouse) => {
                                            if (mouse.button === Qt.RightButton && modelData.rightAction)
                                                modelData.rightAction();
                                            else
                                                modelData.action();
                                        }
                                    }
                                }
                            }
                        }

                        // Pomodoro Focus Timer Row
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 38
                            radius: 12
                            color: root.pomoRunning ? Qt.rgba(Colors.accent.r, Colors.accent.g, Colors.accent.b, 0.14) : Colors.fill3
                            border.width: 1
                            border.color: root.pomoRunning ? Colors.accent : Colors.hairline

                            RowLayout {
                                anchors { fill: parent; leftMargin: 12; rightMargin: 8 }
                                spacing: 8
                                Text {
                                    text: "󰔟"
                                    color: root.pomoRunning ? Colors.accent : Colors.dim
                                    font.family: root.fontMono; font.pixelSize: 15
                                }
                                Text {
                                    text: root.pomoSecs > 0
                                        ? ((root.pomoBreak ? "Break  ·  " : "Focus  ·  ") + root.formatPomo(root.pomoSecs))
                                        : (root.pomoBreak ? "Break  ·  05:00" : ("Pomodoro  ·  " + root.pomoMinutes + ":00"))
                                    color: Colors.fg
                                    font.family: root.fontUI; font.pixelSize: 12; font.weight: Font.Medium
                                }
                                Item { Layout.fillWidth: true }
                                Rectangle {
                                    visible: root.pomoSecs === 0 && !root.pomoBreak
                                    width: 22; height: 22; radius: 8
                                    color: maPomoMinus.containsMouse ? Colors.fill1 : Colors.fill2
                                    Text { anchors.centerIn: parent; text: "-"; color: Colors.fg; font.family: root.fontUI; font.pixelSize: 13; font.weight: Font.Bold }
                                    MouseArea {
                                        id: maPomoMinus
                                        anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onClicked: root.stepPomo(-5)
                                    }
                                }
                                Rectangle {
                                    visible: root.pomoSecs === 0 && !root.pomoBreak
                                    width: 22; height: 22; radius: 8
                                    color: maPomoPlus.containsMouse ? Colors.fill1 : Colors.fill2
                                    Text { anchors.centerIn: parent; text: "+"; color: Colors.fg; font.family: root.fontUI; font.pixelSize: 13; font.weight: Font.Bold }
                                    MouseArea {
                                        id: maPomoPlus
                                        anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onClicked: root.stepPomo(5)
                                    }
                                }
                                Rectangle {
                                    height: 24
                                    Layout.preferredWidth: pomoBtnText.implicitWidth + 18
                                    radius: 10
                                    color: root.pomoRunning ? Colors.fill1 : Colors.accent
                                    Text {
                                        id: pomoBtnText
                                        anchors.centerIn: parent
                                        text: root.pomoRunning ? "Pause" : (root.pomoSecs > 0 ? "Resume" : "Start")
                                        color: root.pomoRunning ? Colors.fg : Colors.bg
                                        font.family: root.fontUI; font.pixelSize: 11; font.weight: Font.DemiBold
                                    }
                                    MouseArea {
                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        onClicked: root.togglePomo()
                                    }
                                }
                                Rectangle {
                                    visible: root.pomoSecs > 0 || root.pomoBreak
                                    width: 24; height: 24; radius: 10
                                    color: maPomoReset.containsMouse ? Colors.fill1 : Colors.fill2
                                    Text {
                                        anchors.centerIn: parent
                                        text: "󰜉"
                                        color: Colors.dim
                                        font.family: root.fontMono; font.pixelSize: 13
                                    }
                                    MouseArea {
                                        id: maPomoReset
                                        anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onClicked: root.resetPomo()
                                    }
                                }
                            }
                        }

                        // Power Row
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8
                            Repeater {
                                model: [
                                    { icon: "󰤄", label: "Suspend", cmd: ["systemctl", "suspend"] },
                                    { icon: "󰗽", label: "Logout",  cmd: ["niri", "msg", "action", "quit", "--skip-confirmation"] },
                                    { icon: "󰜉", label: "Reboot",  cmd: ["systemctl", "reboot"] },
                                    { icon: "󰐥", label: "Power",   cmd: ["systemctl", "poweroff"] }
                                ]
                                Rectangle {
                                    required property var modelData
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 34
                                    radius: 10
                                    color: maP.containsMouse ? Colors.fill1 : Colors.fill3
                                    RowLayout {
                                        anchors.centerIn: parent
                                        spacing: 6
                                        Text { text: modelData.icon; color: Colors.dim; font.family: root.fontMono; font.pixelSize: 13 }
                                        Text { text: modelData.label; color: Colors.dim; font.family: root.fontUI; font.pixelSize: 11 }
                                    }
                                    MouseArea {
                                        id: maP
                                        anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            root.open = false;
                                            Quickshell.execDetached(modelData.cmd);
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
