import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Bluetooth
import Quickshell.Networking
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import Quickshell.Services.Mpris
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// Control center: one pill (network, sound, battery) that opens a panel with
// quick toggles and sliders. Tiles only appear for hardware that exists.
// Wi‑Fi, Bluetooth, Audio and Pantalla open a detail page inside this same
// panel (the › on each tile) instead of jumping to Omarchy's own panels.
Panel {
  id: root
  moduleName: "bruno.control"
  ipcTarget: "bruno.control"

  function glyph(cp) { return String.fromCodePoint(cp) }
  readonly property color fg: bar ? bar.foreground : Commons.Color.foreground
  readonly property bool vertical: bar ? bar.vertical === true : false

  // "" is the main page; "wifi" | "bluetooth" | "audio" | "display" are details.
  property string page: ""
  function openPage(name) { page = name }
  function back() { page = "" }
  // Open straight on a page: qs ipc call bruno.controlpage go wifi
  IpcHandler {
    target: "bruno.controlpage"
    function go(name: string): void {
      var valid = ["", "wifi", "bluetooth", "audio", "display", "battery"]
      root.page = valid.indexOf(name) !== -1 ? name : ""
      root.open()
    }
  }

  // ── Network (nmcli: cheap, polled) ──
  property string netType: ""      // "wifi" | "ethernet" | ""
  property string netName: ""
  property bool hasWifiDevice: false
  readonly property bool wifiOn: Networking.wifiEnabled

  function parseDevices(text) {
    var type = "", name = "", wifi = false
    var lines = String(text || "").split("\n")
    for (var i = 0; i < lines.length && i < 64; i++) {
      var f = lines[i].split(":")
      if (f.length < 3) continue
      if (f[0] === "wifi") wifi = true
      if (f[1] === "connected" && (f[0] === "ethernet" || f[0] === "wifi") && type === "") {
        type = f[0]
        name = f.slice(2).join(":").slice(0, 40)
      }
    }
    netType = type
    netName = name
    hasWifiDevice = wifi
  }

  Process {
    id: netProc
    command: ["nmcli", "-t", "-f", "TYPE,STATE,CONNECTION", "dev"]
    stdout: StdioCollector { waitForEnd: true; onStreamFinished: root.parseDevices(text) }
  }
  Timer {
    interval: root.opened ? 4000 : 20000
    running: true
    repeat: true
    triggeredOnStart: true
    onTriggered: if (!netProc.running) netProc.running = true
  }

  readonly property string netGlyph: netType === "ethernet" ? glyph(0xf0200) : (netType === "wifi" ? glyph(0xf05a9) : glyph(0xf05aa))

  // ── Wi‑Fi list (Quickshell.Networking, scanned only while the page is open) ──
  readonly property var wifiDevice: {
    var devices = Networking.devices ? Networking.devices.values : []
    var fallback = null
    for (var i = 0; i < devices.length; i++) {
      var d = devices[i]
      if (!d || d.type !== DeviceType.Wifi) continue
      if (d.connected) return d
      if (!fallback) fallback = d
    }
    return fallback
  }
  readonly property var wifiObjects: wifiDevice && wifiDevice.networks ? wifiDevice.networks.values : []
  // Rows hold primitives only: a live WifiNetwork in a delegate can be
  // destroyed by NetworkManager mid-incubation and crash the shell.
  readonly property var wifiRows: {
    var rows = []
    var seen = {}
    for (var i = 0; i < wifiObjects.length; i++) {
      var n = wifiObjects[i]
      if (!n || !n.name || seen[n.name]) continue
      seen[n.name] = true
      rows.push({
        ssid: String(n.name).slice(0, 64),
        connected: !!n.connected,
        known: !!n.known,
        signal: Math.round((n.signalStrength || 0) * 100),
        secure: n.security !== WifiSecurityType.Open && n.security !== WifiSecurityType.Owe
      })
    }
    rows.sort(function(a, b) {
      if (a.connected !== b.connected) return a.connected ? -1 : 1
      if (a.known !== b.known) return a.known ? -1 : 1
      return b.signal - a.signal
    })
    return rows.slice(0, 30)
  }
  function networkFor(ssid) {
    for (var i = 0; i < wifiObjects.length; i++)
      if (wifiObjects[i] && wifiObjects[i].name === ssid) return wifiObjects[i]
    return null
  }
  property var scannerDevice: null
  readonly property bool wantScan: opened && page === "wifi" && wifiOn
  function syncScanner() {
    var next = wantScan ? wifiDevice : null
    if (scannerDevice && scannerDevice !== next) scannerDevice.scannerEnabled = false
    scannerDevice = next
    if (scannerDevice) scannerDevice.scannerEnabled = true
  }
  onWantScanChanged: syncScanner()
  onWifiDeviceChanged: syncScanner()
  Component.onDestruction: {
    if (scannerDevice) scannerDevice.scannerEnabled = false
    if (btDiscoveryOwned && btAdapter) btAdapter.discovering = false
  }

  property string wifiBusySsid: ""
  property string wifiFailSsid: ""
  property string passwordSsid: ""
  Timer { id: wifiBusyTimeout; interval: 30000; onTriggered: root.wifiBusySsid = "" }
  function wifiActivate(row) {
    if (wifiBusySsid !== "") return
    var net = networkFor(row.ssid)
    if (!net) return
    wifiFailSsid = ""
    if (row.connected) { wifiBusySsid = row.ssid; wifiBusyTimeout.restart(); net.disconnect(); return }
    if (row.secure && !row.known) { passwordSsid = passwordSsid === row.ssid ? "" : row.ssid; return }
    wifiBusySsid = row.ssid; wifiBusyTimeout.restart(); net.connect()
  }
  function wifiConnectWithPassword(ssid, psk) {
    var net = networkFor(ssid)
    if (!net || psk.length === 0) return
    wifiFailSsid = ""
    wifiBusySsid = ssid; wifiBusyTimeout.restart()
    net.connectWithPsk(psk)
  }
  function wifiSettled(ssid, failed) {
    if (wifiBusySsid !== ssid) return
    wifiBusyTimeout.stop()
    wifiBusySsid = ""
    if (failed) wifiFailSsid = ssid
    else passwordSsid = ""
    if (!netProc.running) netProc.running = true
  }
  Instantiator {
    model: root.page === "wifi" ? root.wifiObjects : []
    delegate: Connections {
      required property var modelData
      target: modelData
      function onConnectedChanged() { root.wifiSettled(modelData.name, false) }
      function onConnectionFailed(reason) { root.wifiSettled(modelData.name, true) }
    }
  }
  function signalGlyph(s) {
    return glyph(s >= 75 ? 0xf0928 : (s >= 50 ? 0xf0925 : (s >= 25 ? 0xf0922 : 0xf091f)))
  }

  // ── Bluetooth ──
  readonly property var btAdapter: Bluetooth.defaultAdapter
  readonly property bool hasBluetooth: btAdapter !== null
  readonly property bool btOn: !!(btAdapter && btAdapter.enabled)
  readonly property string btDevice: {
    var list = Bluetooth.devices ? Bluetooth.devices.values : []
    for (var i = 0; i < list.length; i++)
      if (list[i] && list[i].connected) return list[i].name || ""
    return ""
  }
  function isAddressLike(v) { return /^([0-9a-f]{2}[:-]){5}[0-9a-f]{2}$/i.test(String(v || "")) }
  readonly property var btRows: {
    var list = Bluetooth.devices ? Bluetooth.devices.values : []
    var rows = []
    for (var i = 0; i < list.length; i++) {
      var d = list[i]
      if (!d || !d.address) continue
      var known = !!(d.paired || d.bonded || d.trusted)
      var name = String(d.name || d.deviceName || "")
      if (!known && (name === "" || isAddressLike(name))) continue
      rows.push({
        address: d.address,
        name: (name || d.address).slice(0, 48),
        connected: !!d.connected,
        known: known,
        battery: d.batteryAvailable ? Math.round(d.battery * (d.battery <= 1 ? 100 : 1)) : -1,
        icon: String(d.icon || "")
      })
    }
    rows.sort(function(a, b) {
      if (a.connected !== b.connected) return a.connected ? -1 : 1
      if (a.known !== b.known) return a.known ? -1 : 1
      return a.name.localeCompare(b.name)
    })
    return rows.slice(0, 30)
  }
  function btDeviceFor(address) {
    var list = Bluetooth.devices ? Bluetooth.devices.values : []
    for (var i = 0; i < list.length; i++) if (list[i] && list[i].address === address) return list[i]
    return null
  }
  property var btPending: ({})
  function btActivate(row) {
    if (btPending[row.address]) return
    var action = row.connected ? "disconnect" : (row.known ? "connect" : "pair")
    var p = Object.assign({}, btPending); p[row.address] = action; btPending = p
    Quickshell.execDetached(["omarchy-bluetooth-device", action, row.address])
    btPendingClear.restart()
  }
  // Pending marks clear when the device's state catches up, or after 20 s.
  Timer { id: btPendingClear; interval: 20000; onTriggered: root.btPending = ({}) }
  onBtRowsChanged: {
    var p = {}, changed = false
    for (var a in btPending) {
      var d = btDeviceFor(a)
      var done = !d || (btPending[a] === "disconnect" ? !d.connected : d.connected)
      if (done) changed = true; else p[a] = btPending[a]
    }
    if (changed) btPending = p
  }
  function btGlyph(icon) {
    var s = String(icon).toLowerCase()
    if (s.indexOf("headset") !== -1 || s.indexOf("headphone") !== -1 || s.indexOf("audio") !== -1) return glyph(0xf02cb)
    if (s.indexOf("phone") !== -1) return glyph(0xf011c)
    if (s.indexOf("mouse") !== -1) return glyph(0xf037d)
    if (s.indexOf("keyboard") !== -1) return glyph(0xf030c)
    if (s.indexOf("computer") !== -1) return glyph(0xf0322)
    return glyph(0xf00af)
  }
  // Discover only while the Bluetooth page is open; BlueZ may refuse the
  // first request while the adapter powers up, so keep nudging.
  property bool btDiscoveryOwned: false
  readonly property bool wantDiscovery: opened && page === "bluetooth" && btOn
  Timer {
    interval: 1500
    repeat: true
    triggeredOnStart: true
    running: root.wantDiscovery && root.btAdapter !== null && !root.btAdapter.discovering
    onTriggered: { root.btDiscoveryOwned = true; root.btAdapter.discovering = true }
  }
  onWantDiscoveryChanged: if (!wantDiscovery && btDiscoveryOwned && btAdapter) { btAdapter.discovering = false; btDiscoveryOwned = false }

  // ── Sound ──
  readonly property var sink: Pipewire.defaultAudioSink
  readonly property var source: Pipewire.defaultAudioSource
  PwObjectTracker { objects: [root.sink, root.source].filter(function(o) { return !!o }) }
  readonly property real volume: sink && sink.audio ? sink.audio.volume : 0
  readonly property bool muted: sink && sink.audio ? sink.audio.muted : false
  readonly property real micVolume: source && source.audio ? source.audio.volume : 0
  readonly property bool micMuted: source && source.audio ? source.audio.muted : false
  readonly property string volumeGlyph: muted || volume <= 0.001 ? glyph(0xf075f) : (volume < 0.34 ? glyph(0xf057f) : (volume < 0.67 ? glyph(0xf0580) : glyph(0xf057e)))

  readonly property var pwNodes: Pipewire.nodes ? Pipewire.nodes.values : []
  readonly property var sinks: pwNodes.filter(function(n) { return n && n.isSink && !n.isStream && n.audio })
  readonly property var sources: pwNodes.filter(function(n) {
    return n && !n.isSink && !n.isStream && n.audio && String(n.name || "").indexOf(".monitor") === -1
  })
  function nodeLabel(n) {
    if (!n) return "Desconocido"
    return String(n.nickname || n.description || n.name || "Desconocido").slice(0, 60)
  }
  function sinkGlyph(n) {
    var s = (String(n.name) + " " + String(n.description)).toLowerCase()
    if (s.indexOf("bluez") !== -1 || s.indexOf("bluetooth") !== -1) return glyph(0xf00af)
    if (s.indexOf("headphone") !== -1 || s.indexOf("headset") !== -1) return glyph(0xf02cb)
    if (s.indexOf("hdmi") !== -1 || s.indexOf("displayport") !== -1) return glyph(0xf0379)
    return glyph(0xf04c3)
  }
  function setSink(n) {
    if (!n) return
    Pipewire.preferredDefaultAudioSink = n
    if (n.id !== undefined && n.name) Quickshell.execDetached(["omarchy-audio-output-set-default", String(n.id), String(n.name)])
  }
  function setSource(n) {
    if (!n) return
    Pipewire.preferredDefaultAudioSource = n
    if (n.id !== undefined && n.name) Quickshell.execDetached(["omarchy-audio-input-set-default", String(n.id), String(n.name)])
  }

  // ── Per-app volume: playback streams, bound only while the Audio page is open ──
  readonly property var appStreams: {
    if (page !== "audio") return []
    var list = []
    for (var i = 0; i < pwNodes.length && list.length < 12; i++) {
      var n = pwNodes[i]
      if (!n || !n.isStream) continue
      var cls = String(n.type || "")
      var playback = n.isSink === true || cls.indexOf("Output") !== -1
      if (!playback) continue
      if (String(n.name || "").indexOf("omarchy_speaker_tuning") === 0) continue
      list.push(n)
    }
    return list
  }
  PwObjectTracker { objects: root.appStreams }
  // node.properties is only valid once the node is bound (tracked above).
  function streamProps(n) { return n && n.ready && n.properties ? n.properties : ({}) }
  function streamLabel(n) {
    var p = streamProps(n)
    var label = String(p["application.name"] || n.description || p["media.name"] || n.name || "Aplicación")
    if (label.toLowerCase() === "spotify") label = "Spotify"
    return label.slice(0, 48)
  }
  function streamDetail(n) {
    var p = streamProps(n)
    var media = String(p["media.name"] || "")
    return media && media !== streamLabel(n) ? media.slice(0, 60) : ""
  }
  function streamIcon(n) {
    var p = streamProps(n)
    var name = String(p["application.icon-name"] || p["application.process.binary"] || "").toLowerCase()
    return name ? Quickshell.iconPath(name, true) : ""
  }

  // ── Battery ──
  readonly property var battery: UPower.displayDevice
  readonly property bool hasBattery: !!(battery && battery.isPresent)
  readonly property int batteryPercent: hasBattery ? Math.round(battery.percentage * (battery.percentage <= 1 ? 100 : 1)) : 0
  readonly property bool charging: hasBattery && battery.state === UPowerDeviceState.Charging
  readonly property bool pluggedFull: hasBattery && !UPower.onBattery
    && (battery.state === UPowerDeviceState.FullyCharged || battery.state === UPowerDeviceState.PendingCharge)
  readonly property bool batteryLow: hasBattery && UPower.onBattery && batteryPercent <= 15
  readonly property string batteryGlyph: {
    var p = batteryPercent
    if (charging) {
      var c = [0xf089c, 0xf0086, 0xf0087, 0xf0088, 0xf089d, 0xf0089, 0xf089e, 0xf008a, 0xf008b, 0xf0085]
      return glyph(c[Math.max(0, Math.min(9, Math.ceil(p / 10) - 1))])
    }
    if (pluggedFull) return glyph(0xf06a5)  // battery + plug
    if (p <= 5) return glyph(0xf0083)       // battery-alert
    var d = [0xf007a, 0xf007b, 0xf007c, 0xf007d, 0xf007e, 0xf007f, 0xf0080, 0xf0081, 0xf0082, 0xf0079]
    return glyph(d[Math.max(0, Math.min(9, Math.ceil(p / 10) - 1))])
  }
  readonly property color batteryColor: charging ? Commons.Color.accent : (batteryLow ? Commons.Color.urgent : root.fg)
  function formatDuration(seconds) {
    var s = Math.round(seconds || 0)
    if (s <= 0) return ""
    var h = Math.floor(s / 3600), m = Math.round((s % 3600) / 60)
    return h > 0 ? h + " h " + (m < 10 ? "0" : "") + m + " min" : m + " min"
  }
  readonly property string batteryDetail: {
    if (!hasBattery) return ""
    if (charging) {
      var t = formatDuration(battery.timeToFull)
      return "Cargando" + (t ? " · llena en " + t : "")
    }
    if (pluggedFull) return "Enchufada"
    var e = formatDuration(battery.timeToEmpty)
    return e ? "Quedan " + e : "Con batería"
  }

  // ── Power profile (omarchy-powerprofiles-*: remembered per AC / battery) ──
  property var profiles: []          // available, e.g. ["power-saver", "balanced", "performance"]
  property string profile: ""        // active one
  Process {
    id: profilesProc
    command: ["omarchy-powerprofiles-list", "--active-state"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var list = [], active = ""
        var lines = String(text).split("\n")
        for (var i = 0; i < lines.length && i < 8; i++) {
          var f = lines[i].split("\t")
          if (!f[0]) continue
          list.push(f[0])
          if (f[1] === "1") active = f[0]
        }
        root.profiles = list
        root.profile = active
      }
    }
  }
  Process { id: profileSetProc; onExited: if (!profilesProc.running) profilesProc.running = true }
  function setProfile(name) {
    if (profileSetProc.running) return
    profile = name
    profileSetProc.command = ["omarchy-powerprofiles-set", UPower.onBattery ? "battery" : "ac", name]
    profileSetProc.running = true
  }
  function profileInfo(name) {
    if (name === "power-saver") return { title: "Ahorro", sub: "Más batería, menos velocidad", icon: glyph(0xf032a) }
    if (name === "performance") return { title: "Rendimiento", sub: "Más velocidad, gasta más", icon: glyph(0xf04c5) }
    return { title: "Equilibrado", sub: "El modo normal", icon: glyph(0xf0f86) }
  }

  // ── Display (brightness) ──
  property int brightness: -1
  Process {
    id: brightReadProc
    command: ["brightnessctl", "-m"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var f = String(text).split("\n")[0].split(",")
        var v = f.length > 3 ? parseInt(f[3]) : NaN
        root.brightness = isNaN(v) ? -1 : Math.max(0, Math.min(100, v))
      }
    }
  }
  Process { id: brightSetProc }
  property int brightnessPending: -1
  Timer {
    id: brightDebounce
    interval: 60
    onTriggered: {
      if (brightSetProc.running) { restart(); return }
      brightSetProc.command = ["omarchy-brightness-display", "--no-osd", Math.max(1, root.brightnessPending) + "%"]
      brightSetProc.running = true
    }
  }
  function setBrightness(v) {
    brightness = Math.round(v * 100)
    brightnessPending = brightness
    brightDebounce.restart()
  }

  // ── Night light / do not disturb (polled while open) ──
  property bool nightLight: false
  property bool dnd: false
  Process {
    id: nightProc
    command: ["omarchy", "toggle", "nightlight", "--status"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        try { root.nightLight = JSON.parse(text).enabled === true } catch (e) {}
      }
    }
  }
  Process {
    id: dndProc
    command: ["omarchy-shell", "notifications", "isDnd"]
    stdout: StdioCollector { waitForEnd: true; onStreamFinished: root.dnd = String(text).trim() === "on" }
  }
  // Music lights (frame around the windows and the pill's halo), owned by bruno.music.
  property bool musicLights: true
  Process {
    id: lightsProc
    command: ["omarchy-shell", "bruno.lights", "status"]
    stdout: StdioCollector { waitForEnd: true; onStreamFinished: root.musicLights = String(text).trim() !== "off" }
  }
  Process { id: actionProc; onExited: root.refreshToggles() }
  function refreshToggles() {
    if (!nightProc.running) nightProc.running = true
    if (!dndProc.running) dndProc.running = true
    if (!lightsProc.running) lightsProc.running = true
  }
  function run(cmd) {
    if (actionProc.running) return
    actionProc.command = cmd
    actionProc.running = true
  }
  onOpenedChanged: {
    if (opened) {
      refreshToggles()
      if (!netProc.running) netProc.running = true
      if (!brightReadProc.running) brightReadProc.running = true
      if (!profilesProc.running) profilesProc.running = true
    } else {
      page = ""
      passwordSsid = ""
      wifiFailSsid = ""
    }
  }
  onPageChanged: if (page === "display" && !brightReadProc.running) brightReadProc.running = true

  // Colours: volume follows the playing cover, like the new OSD.
  readonly property var players: Mpris.players ? Mpris.players.values : []
  readonly property var playingPlayer: {
    for (var i = 0; i < players.length; i++) if (players[i] && players[i].isPlaying) return players[i]
    return null
  }
  CoverPalette {
    id: coverColors
    artUrl: root.playingPlayer ? (root.playingPlayer.trackArtUrl || "") : ""
    opacity: 0
  }

  // ── Pill ──
  visible: !vertical
  implicitWidth: visible ? pill.width + Style.space(4) : 0
  implicitHeight: bar ? bar.barSize : Style.bar.sizeHorizontal

  Rectangle {
    id: pill
    anchors.centerIn: parent
    height: Math.round(root.implicitHeight * 0.82)
    width: pillRow.implicitWidth + Style.space(18)
    radius: height / 2
    // Neutral like the other islands; the accent is kept for what is active.
    color: Util.alpha(root.fg, hover.hovered || root.opened ? 0.14 : 0.07)
    border.width: 1
    border.color: root.charging ? Util.alpha(Commons.Color.accent, 0.55)
      : Util.alpha(root.fg, hover.hovered || root.opened ? 0.25 : 0.14)
    Behavior on color { ColorAnimation { duration: Style.duration(150) } }
    Behavior on border.color { ColorAnimation { duration: Style.duration(180) } }

    Row {
      id: pillRow
      anchors.centerIn: parent
      spacing: Style.space(9)

      PillText { text: root.netGlyph; opacity: root.netType === "" ? 0.5 : 1 }
      PillText { visible: root.hasBluetooth; text: root.glyph(0xf00af); opacity: root.btOn ? 1 : 0.5 }
      PillText { text: root.volumeGlyph }
      Row {
        spacing: Style.space(4)
        anchors.verticalCenter: parent.verticalCenter
        PillText {
          visible: root.hasBattery
          text: root.batteryGlyph
          color: root.batteryColor
        }
        PillText {
          text: root.hasBattery ? Commons.I18n.formatNumber(root.batteryPercent) + "%" : Commons.I18n.formatNumber(Math.round(root.volume * 100)) + "%"
          font.pixelSize: Style.font.bodySmall
          color: root.hasBattery ? root.batteryColor : root.fg
        }
      }
    }

    HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
    MouseArea {
      anchors.fill: parent
      acceptedButtons: Qt.LeftButton | Qt.MiddleButton
      onClicked: function(mouse) {
        if (mouse.button === Qt.MiddleButton) { if (root.sink && root.sink.audio) root.sink.audio.muted = !root.sink.audio.muted }
        else root.toggle()
      }
      onWheel: function(wheel) {
        if (!root.sink || !root.sink.audio) return
        var step = wheel.angleDelta.y > 0 ? 0.05 : -0.05
        root.sink.audio.volume = Math.max(0, Math.min(1, root.sink.audio.volume + step))
      }
    }
  }

  component PillText: Text {
    textFormat: Text.PlainText
    anchors.verticalCenter: parent ? parent.verticalCenter : undefined
    color: root.fg
    font.family: Style.font.family
    font.pixelSize: Style.font.body
  }

  component RowLabel: Text {
    textFormat: Text.PlainText
    color: root.fg
    font.family: Style.font.family
    font.pixelSize: Style.font.bodySmall
    elide: Text.ElideRight
  }

  // ── Panel ──
  KeyboardPanel {
    id: panel
    anchorItem: pill
    owner: root
    bar: root.bar
    open: root.opened
    focusTarget: panel.loadedContent
    contentWidth: Style.space(380)
    contentHeight: panel.fittedContentHeight(panel.loadedContentHeight)

    content: PanelKeyCatcher {
      id: keys
      anchors.fill: parent
      implicitHeight: root.page === "" ? mainPage.implicitHeight : detailPage.implicitHeight
      onCloseRequested: if (root.page !== "") { root.back(); keys.forceActiveFocus() } else root.close()
      onTabRequested: function(direction) { root.switchPanel(direction) }

      // ── Main page ──
      Column {
        id: mainPage
        visible: root.page === ""
        width: parent.width
        spacing: Style.space(14)

        Grid {
          id: tiles
          width: parent.width
          columns: 2
          spacing: Style.space(10)
          readonly property real tileWidth: (width - spacing) / 2

          Tile {
            visible: root.hasWifiDevice
            title: "Wi‑Fi"
            subtitle: root.wifiOn ? (root.netType === "wifi" ? root.netName : "Encendido") : "Apagado"
            icon: root.glyph(root.wifiOn ? 0xf05a9 : 0xf05aa)
            active: root.wifiOn
            detail: true
            onClicked: Networking.wifiEnabled = !Networking.wifiEnabled
            onDetailClicked: root.openPage("wifi")
          }
          Tile {
            visible: root.hasBluetooth
            title: "Bluetooth"
            subtitle: root.btOn ? (root.btDevice || "Encendido") : "Apagado"
            icon: root.glyph(0xf00af)
            active: root.btOn
            detail: true
            onClicked: if (root.btAdapter) root.btAdapter.enabled = !root.btAdapter.enabled
            onDetailClicked: root.openPage("bluetooth")
          }
          Tile {
            visible: root.netType === "ethernet"
            title: "Cable"
            subtitle: root.netName
            icon: root.glyph(0xf0200)
            active: true
          }
          Tile {
            title: "No molestar"
            subtitle: root.dnd ? "Activado" : "Apagado"
            icon: root.glyph(root.dnd ? 0xf009b : 0xf009a)
            active: root.dnd
            onClicked: root.run(["omarchy-toggle-notification-silencing"])
          }
          Tile {
            title: "Luz nocturna"
            subtitle: root.nightLight ? "Encendida" : "Apagada"
            icon: root.glyph(0xf0594)
            active: root.nightLight
            detail: true
            onClicked: root.run(["omarchy", "toggle", "nightlight"])
            onDetailClicked: root.openPage("display")
          }
          Tile {
            title: "Micrófono"
            subtitle: root.micMuted ? "Silenciado" : "Activo"
            icon: root.glyph(root.micMuted ? 0xf036d : 0xf036c)
            active: !root.micMuted
            onClicked: if (root.source && root.source.audio) root.source.audio.muted = !root.source.audio.muted
          }
          Tile {
            title: "Luces de música"
            subtitle: root.musicLights ? "Encendidas" : "Apagadas"
            icon: root.glyph(root.musicLights ? 0xf075a : 0xf075b)
            active: root.musicLights
            onClicked: root.run(["omarchy-shell", "bruno.lights", "toggle"])
          }
        }

        SliderRow {
          label: "Volumen"
          icon: root.volumeGlyph
          value: root.volume
          tones: coverColors.colors
          detail: true
          onMoved: function(v) { if (root.sink && root.sink.audio) { root.sink.audio.muted = false; root.sink.audio.volume = v } }
          onIconClicked: if (root.sink && root.sink.audio) root.sink.audio.muted = !root.sink.audio.muted
          onDetailClicked: root.openPage("audio")
        }

        SliderRow {
          visible: root.brightness >= 0
          label: "Brillo"
          icon: root.glyph(0xf00df)
          value: Math.max(0, root.brightness) / 100
          tones: [Commons.Color.accent, Commons.Color.accent, Commons.Color.accent]
          detail: true
          onMoved: function(v) { root.setBrightness(Math.max(0.01, v)) }
          onDetailClicked: root.openPage("display")
        }

        // Battery line: icon, percent and what it is doing; opens the battery page.
        Rectangle {
          visible: root.hasBattery
          width: parent.width
          height: Style.space(34)
          radius: Math.min(Style.cornerRadius, height / 2)
          color: Util.alpha(root.fg, battHover.hovered ? 0.1 : 0.0)
          HoverHandler { id: battHover; cursorShape: Qt.PointingHandCursor }
          MouseArea { anchors.fill: parent; onClicked: root.openPage("battery") }
          Text {
            anchors.right: parent.right
            anchors.rightMargin: Style.space(4)
            anchors.verticalCenter: parent.verticalCenter
            textFormat: Text.PlainText
            text: root.profileInfo(root.profile).title + "  " + root.glyph(0xf0142)
            visible: root.profile !== ""
            color: Util.alpha(root.fg, 0.6)
            font.family: Style.font.family
            font.pixelSize: Style.font.caption
          }
        Row {
          x: Style.space(4)
          anchors.verticalCenter: parent.verticalCenter
          spacing: Style.space(8)
          Text {
            textFormat: Text.PlainText
            anchors.verticalCenter: parent.verticalCenter
            text: root.batteryGlyph
            color: root.batteryColor
            font.family: Style.font.family
            font.pixelSize: Style.font.body
          }
          Text {
            textFormat: Text.PlainText
            anchors.verticalCenter: parent.verticalCenter
            text: Commons.I18n.formatNumber(root.batteryPercent) + "% · " + root.batteryDetail
            color: root.charging ? Commons.Color.accent : (root.batteryLow ? Commons.Color.urgent : Util.alpha(root.fg, 0.7))
            font.family: Style.font.family
            font.pixelSize: Style.font.caption
          }
        }
        }
      }

      // ── Detail pages ──
      Column {
        id: detailPage
        visible: root.page !== ""
        width: parent.width
        spacing: Style.space(10)

        // Header: back, title, and the on/off switch where it applies.
        Item {
          width: parent.width
          height: Style.space(34)

          Rectangle {
            id: backBtn
            width: Style.space(30); height: width; radius: width / 2
            anchors.verticalCenter: parent.verticalCenter
            color: Util.alpha(root.fg, backHover.hovered ? 0.14 : 0.07)
            Text {
              anchors.centerIn: parent
              textFormat: Text.PlainText
              text: root.glyph(0xf0141)
              color: root.fg
              font.family: Style.font.family
              font.pixelSize: Style.font.title
            }
            HoverHandler { id: backHover; cursorShape: Qt.PointingHandCursor }
            MouseArea { anchors.fill: parent; onClicked: root.back() }
          }
          Text {
            anchors.left: backBtn.right
            anchors.leftMargin: Style.space(10)
            anchors.verticalCenter: parent.verticalCenter
            textFormat: Text.PlainText
            text: ({ wifi: "Wi‑Fi", bluetooth: "Bluetooth", audio: "Audio", display: "Pantalla", battery: "Batería" })[root.page] || ""
            color: root.fg
            font.family: Style.font.family
            font.pixelSize: Style.font.body
            font.bold: true
          }
          ToggleSwitch {
            visible: root.page === "wifi" || root.page === "bluetooth"
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            cursorRing: false
            foreground: root.fg
            checked: root.page === "wifi" ? root.wifiOn : root.btOn
            onToggled: {
              if (root.page === "wifi") Networking.wifiEnabled = !Networking.wifiEnabled
              else if (root.btAdapter) root.btAdapter.enabled = !root.btAdapter.enabled
            }
          }
        }

        // Scrollable list area shared by the pages.
        Flickable {
          id: listArea
          width: parent.width
          height: Math.min(contentHeight, Style.space(340))
          contentHeight: listColumn.implicitHeight
          clip: true
          boundsBehavior: Flickable.StopAtBounds

          Column {
            id: listColumn
            width: listArea.width
            spacing: Style.space(4)

            // Wi‑Fi
            Hint {
              text: root.page !== "wifi" ? "" : !root.wifiOn ? "El Wi‑Fi está apagado." : (root.wifiRows.length === 0 ? "Buscando redes…" : "")
            }
            Repeater {
              model: root.page === "wifi" && root.wifiOn ? root.wifiRows : []
              delegate: Column {
                id: wrow
                required property var modelData
                width: listColumn.width
                spacing: Style.space(4)
                readonly property bool busy: root.wifiBusySsid === modelData.ssid
                readonly property bool asking: root.passwordSsid === modelData.ssid

                ListRow {
                  icon: root.signalGlyph(wrow.modelData.signal)
                  title: wrow.modelData.ssid
                  subtitle: wrow.busy ? (wrow.modelData.connected ? "Desconectando…" : "Conectando…")
                    : (root.wifiFailSsid === wrow.modelData.ssid ? "No se pudo conectar"
                    : (wrow.modelData.connected ? "Conectada" : (wrow.modelData.known ? "Guardada" : (wrow.modelData.secure ? "Protegida" : "Abierta"))))
                  trailing: wrow.modelData.secure ? root.glyph(0xf033e) : ""
                  active: wrow.modelData.connected
                  onClicked: root.wifiActivate(wrow.modelData)
                }
                Row {
                  visible: wrow.asking
                  width: parent.width
                  spacing: Style.space(8)
                  TextField {
                    id: psk
                    width: parent.width - joinBtn.width - Style.space(8)
                    password: true
                    placeholderText: "Contraseña"
                    foreground: root.fg
                    onVisibleChanged: if (visible) { text = ""; forceActiveFocus() }
                    onAccepted: root.wifiConnectWithPassword(wrow.modelData.ssid, text)
                    Keys.onEscapePressed: { root.passwordSsid = ""; keys.forceActiveFocus() }
                  }
                  Button {
                    id: joinBtn
                    text: "Unirse"
                    onClicked: root.wifiConnectWithPassword(wrow.modelData.ssid, psk.text)
                  }
                }
              }
            }

            // Bluetooth
            Hint {
              text: root.page !== "bluetooth" ? "" : !root.btOn ? "El Bluetooth está apagado." : (root.btRows.length === 0 ? "Buscando dispositivos…" : "")
            }
            Repeater {
              model: root.page === "bluetooth" && root.btOn ? root.btRows : []
              delegate: ListRow {
                required property var modelData
                readonly property string pending: root.btPending[modelData.address] || ""
                icon: root.btGlyph(modelData.icon)
                title: modelData.name
                subtitle: pending === "disconnect" ? "Desconectando…"
                  : (pending !== "" ? "Conectando…"
                  : (modelData.connected ? "Conectado" + (modelData.battery >= 0 ? " · " + modelData.battery + "%" : "")
                  : (modelData.known ? "Vinculado" : "Disponible")))
                active: modelData.connected
                onClicked: root.btActivate(modelData)
              }
            }

            // Audio
            SectionTitle { visible: root.page === "audio"; text: "Salida" }
            Repeater {
              model: root.page === "audio" ? root.sinks : []
              delegate: ListRow {
                required property var modelData
                icon: root.sinkGlyph(modelData)
                title: root.nodeLabel(modelData)
                active: root.sink === modelData
                trailing: active ? root.glyph(0xf012c) : ""
                onClicked: root.setSink(modelData)
              }
            }
            SectionTitle { visible: root.page === "audio" && root.sources.length > 0; text: "Entrada" }
            Repeater {
              model: root.page === "audio" ? root.sources : []
              delegate: ListRow {
                required property var modelData
                icon: root.glyph(0xf036c)
                title: root.nodeLabel(modelData)
                active: root.source === modelData
                trailing: active ? root.glyph(0xf012c) : ""
                onClicked: root.setSource(modelData)
              }
            }
          }
        }

        // Audio sliders under the device lists.
        SliderRow {
          visible: root.page === "audio"
          label: "Volumen"
          icon: root.volumeGlyph
          value: root.volume
          tones: coverColors.colors
          onMoved: function(v) { if (root.sink && root.sink.audio) { root.sink.audio.muted = false; root.sink.audio.volume = v } }
          onIconClicked: if (root.sink && root.sink.audio) root.sink.audio.muted = !root.sink.audio.muted
        }
        SliderRow {
          visible: root.page === "audio"
          label: "Micrófono"
          icon: root.glyph(root.micMuted ? 0xf036d : 0xf036c)
          value: root.micMuted ? 0 : root.micVolume
          tones: [Commons.Color.accent, Commons.Color.accent, Commons.Color.accent]
          onMoved: function(v) { if (root.source && root.source.audio) { root.source.audio.muted = false; root.source.audio.volume = v } }
          onIconClicked: if (root.source && root.source.audio) root.source.audio.muted = !root.source.audio.muted
        }

        // Per-app volume.
        SectionTitle { visible: root.page === "audio"; text: "Aplicaciones" }
        Hint {
          text: root.page === "audio" && root.appStreams.length === 0 ? "Ninguna aplicación está reproduciendo sonido." : ""
        }
        Repeater {
          model: root.appStreams
          delegate: Column {
            id: appRow
            required property var modelData
            readonly property bool appMuted: modelData.audio ? modelData.audio.muted : false
            width: detailPage.width
            spacing: Style.space(2)

            Row {
              spacing: Style.space(6)
              RowLabel {
                text: root.streamLabel(appRow.modelData)
                font.bold: true
                font.pixelSize: Style.font.caption
              }
              RowLabel {
                visible: text !== ""
                width: Math.min(implicitWidth, detailPage.width * 0.6)
                text: root.streamDetail(appRow.modelData)
                color: Util.alpha(root.fg, 0.5)
                font.pixelSize: Style.font.caption
              }
            }
            SliderRow {
              icon: appRow.appMuted ? root.glyph(0xf075f) : root.glyph(0xf057e)
              iconSource: appRow.appMuted ? "" : root.streamIcon(appRow.modelData)
              value: appRow.appMuted || !appRow.modelData.audio ? 0 : appRow.modelData.audio.volume
              tones: [Commons.Color.accent, Commons.Color.accent, Commons.Color.accent]
              opacity: appRow.appMuted ? 0.6 : 1
              onMoved: function(v) { if (appRow.modelData.audio) { appRow.modelData.audio.muted = false; appRow.modelData.audio.volume = v } }
              onIconClicked: if (appRow.modelData.audio) appRow.modelData.audio.muted = !appRow.modelData.audio.muted
            }
          }
        }

        // Display
        SliderRow {
          visible: root.page === "display"
          label: "Brillo"
          icon: root.glyph(0xf00df)
          value: Math.max(0, root.brightness) / 100
          tones: [Commons.Color.accent, Commons.Color.accent, Commons.Color.accent]
          onMoved: function(v) { root.setBrightness(Math.max(0.01, v)) }
        }
        Grid {
          visible: root.page === "display"
          width: parent.width
          columns: 2
          spacing: Style.space(10)
          Tile {
            width: (parent.width - parent.spacing) / 2
            title: "Luz nocturna"
            subtitle: root.nightLight ? "Encendida" : "Apagada"
            icon: root.glyph(0xf0594)
            active: root.nightLight
            onClicked: root.run(["omarchy", "toggle", "nightlight"])
          }
        }

        // Battery: state and energy mode.
        Column {
          visible: root.page === "battery"
          width: parent.width
          spacing: Style.space(4)
          Row {
            spacing: Style.space(10)
            bottomPadding: Style.space(6)
            Text {
              textFormat: Text.PlainText
              anchors.verticalCenter: parent.verticalCenter
              text: root.batteryGlyph
              color: root.batteryColor
              font.family: Style.font.family
              font.pixelSize: Style.font.title
            }
            Column {
              anchors.verticalCenter: parent.verticalCenter
              RowLabel {
                text: Commons.I18n.formatNumber(root.batteryPercent) + "%"
                color: root.batteryColor
                font.bold: true
              }
              RowLabel {
                text: root.batteryDetail
                color: Util.alpha(root.fg, 0.6)
                font.pixelSize: Style.font.caption
              }
            }
          }
          SectionTitle { text: "Modo de energía" + (UPower.onBattery ? " (con batería)" : " (enchufada)") }
          Repeater {
            model: root.page === "battery" ? root.profiles : []
            delegate: ListRow {
              required property var modelData
              readonly property var info: root.profileInfo(modelData)
              icon: info.icon
              title: info.title
              subtitle: info.sub
              active: root.profile === modelData
              trailing: active ? root.glyph(0xf012c) : ""
              onClicked: root.setProfile(modelData)
            }
          }
          Hint {
            text: "Se recuerda por separado para cuando está enchufada y para cuando usa batería."
          }
        }
      }
    }
  }

  component Hint: Text {
    visible: text !== ""
    width: parent ? parent.width : 0
    topPadding: Style.space(6)
    bottomPadding: Style.space(6)
    textFormat: Text.PlainText
    color: Util.alpha(root.fg, 0.6)
    font.family: Style.font.family
    font.pixelSize: Style.font.caption
    wrapMode: Text.WordWrap
  }

  component SectionTitle: Text {
    width: parent ? parent.width : 0
    topPadding: Style.space(6)
    textFormat: Text.PlainText
    color: Util.alpha(root.fg, 0.55)
    font.family: Style.font.family
    font.pixelSize: Style.font.caption
    font.bold: true
  }

  // One row in a detail list: icon, name, status and an optional trailing glyph.
  component ListRow: Rectangle {
    id: lrow
    property string icon: ""
    property string title: ""
    property string subtitle: ""
    property string trailing: ""
    property bool active: false
    signal clicked()

    width: parent ? parent.width : 0
    height: Style.space(subtitle !== "" ? 46 : 38)
    radius: Math.min(Style.cornerRadius, Style.space(10))
    color: active ? Util.alpha(Commons.Color.accent, rowHover.hovered ? 0.3 : 0.22)
      : Util.alpha(root.fg, rowHover.hovered ? 0.1 : 0.0)
    Behavior on color { ColorAnimation { duration: Style.duration(120) } }

    Text {
      id: rowIcon
      x: Style.space(10)
      width: Style.space(24)
      anchors.verticalCenter: parent.verticalCenter
      textFormat: Text.PlainText
      text: lrow.icon
      color: lrow.active ? Commons.Color.accent : root.fg
      font.family: Style.font.family
      font.pixelSize: Style.font.body
    }
    Column {
      anchors.left: rowIcon.right
      anchors.leftMargin: Style.space(8)
      anchors.right: rowTrail.left
      anchors.rightMargin: Style.space(8)
      anchors.verticalCenter: parent.verticalCenter
      RowLabel { width: parent.width; text: lrow.title; font.bold: lrow.active }
      RowLabel {
        visible: lrow.subtitle !== ""
        width: parent.width
        text: lrow.subtitle
        color: Util.alpha(root.fg, 0.6)
        font.pixelSize: Style.font.caption
      }
    }
    Text {
      id: rowTrail
      anchors.right: parent.right
      anchors.rightMargin: Style.space(12)
      anchors.verticalCenter: parent.verticalCenter
      textFormat: Text.PlainText
      text: lrow.trailing
      color: Util.alpha(root.fg, 0.6)
      font.family: Style.font.family
      font.pixelSize: Style.font.bodySmall
    }
    HoverHandler { id: rowHover; cursorShape: Qt.PointingHandCursor }
    MouseArea { anchors.fill: parent; onClicked: lrow.clicked() }
  }

  // Big rounded toggle tile; with `detail` a › zone on the right opens its page.
  component Tile: Rectangle {
    id: tile
    property string title: ""
    property string subtitle: ""
    property string icon: ""
    property bool active: false
    property bool detail: false
    signal clicked()
    signal detailClicked()

    width: tiles.tileWidth
    height: Style.space(58)
    radius: Math.min(Style.cornerRadius, height / 2)
    color: active ? Commons.Color.accent : Util.alpha(root.fg, tileHover.hovered ? 0.12 : 0.07)
    Behavior on color { ColorAnimation { duration: Style.duration(150) } }
    readonly property color ink: active ? ((0.2126 * Commons.Color.accent.r + 0.7152 * Commons.Color.accent.g + 0.0722 * Commons.Color.accent.b) > 0.55 ? "#151515" : "#ffffff") : root.fg
    readonly property real detailWidth: detail ? Style.space(30) : 0

    Row {
      anchors.verticalCenter: parent.verticalCenter
      x: Style.space(12)
      spacing: Style.space(10)
      width: parent.width - Style.space(24) - tile.detailWidth

      Text {
        textFormat: Text.PlainText
        anchors.verticalCenter: parent.verticalCenter
        text: tile.icon
        color: tile.ink
        font.family: Style.font.family
        font.pixelSize: Style.font.title
      }
      Column {
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width - Style.space(34)
        Text {
          textFormat: Text.PlainText
          width: parent.width
          text: tile.title
          color: tile.ink
          font.family: Style.font.family
          font.pixelSize: Style.font.bodySmall
          font.bold: true
          elide: Text.ElideRight
        }
        Text {
          textFormat: Text.PlainText
          width: parent.width
          text: tile.subtitle
          color: Util.alpha(tile.ink, 0.75)
          font.family: Style.font.family
          font.pixelSize: Style.font.caption
          elide: Text.ElideRight
        }
      }
    }

    HoverHandler { id: tileHover; cursorShape: Qt.PointingHandCursor }
    MouseArea { anchors.fill: parent; onClicked: tile.clicked() }

    // The › zone: a separator line and a chevron, with its own hover.
    Item {
      visible: tile.detail
      anchors.right: parent.right
      anchors.top: parent.top
      anchors.bottom: parent.bottom
      width: tile.detailWidth + Style.space(6)

      Rectangle {
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        width: 1
        height: parent.height * 0.5
        color: Util.alpha(tile.ink, 0.25)
      }
      Rectangle {
        anchors.fill: parent
        anchors.margins: Style.space(3)
        anchors.leftMargin: Style.space(4)
        radius: Math.min(Style.cornerRadius, height / 2)
        color: Util.alpha(tile.ink, chevHover.hovered ? 0.14 : 0)
      }
      Text {
        anchors.centerIn: parent
        textFormat: Text.PlainText
        text: root.glyph(0xf0142)
        color: tile.ink
        font.family: Style.font.family
        font.pixelSize: Style.font.title
      }
      HoverHandler { id: chevHover; cursorShape: Qt.PointingHandCursor }
      MouseArea { anchors.fill: parent; onClicked: tile.detailClicked() }
    }
  }

  // Label, icon (click to mute) and a rounded gradient slider; with `detail`
  // a › at the end opens its page.
  component SliderRow: Item {
    id: sliderRow
    property string label: ""
    property string icon: ""
    property string iconSource: ""   // app icon image; falls back to the glyph
    property real value: 0
    property var tones: [Commons.Color.accent, Commons.Color.accent, Commons.Color.accent]
    property bool detail: false
    signal moved(real v)
    signal iconClicked()
    signal detailClicked()

    width: parent ? parent.width : 0
    height: Style.space(30)

    Text {
      id: sliderIcon
      textFormat: Text.PlainText
      anchors.verticalCenter: parent.verticalCenter
      width: Style.space(26)
      text: appImage.status === Image.Ready ? "" : sliderRow.icon
      color: root.fg
      font.family: Style.font.family
      font.pixelSize: Style.font.title
      Image {
        id: appImage
        anchors.verticalCenter: parent.verticalCenter
        width: Style.space(20); height: width
        sourceSize.width: width * 2; sourceSize.height: height * 2
        source: sliderRow.iconSource
        visible: status === Image.Ready
        asynchronous: true
      }
      MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: sliderRow.iconClicked() }
    }

    Item {
      id: track
      anchors.left: sliderIcon.right
      anchors.leftMargin: Style.space(8)
      anchors.right: pct.left
      anchors.rightMargin: Style.space(10)
      anchors.verticalCenter: parent.verticalCenter
      height: Style.space(12)

      Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: Util.alpha(root.fg, 0.12)
      }
      Rectangle {
        height: parent.height
        radius: height / 2
        width: Math.max(sliderRow.value > 0 ? height : 0, parent.width * Math.max(0, Math.min(1, sliderRow.value)))
        gradient: Gradient {
          orientation: Gradient.Horizontal
          GradientStop { position: 0.0; color: sliderRow.tones[0] }
          GradientStop { position: 0.5; color: sliderRow.tones[1 % sliderRow.tones.length] }
          GradientStop { position: 1.0; color: sliderRow.tones[2 % sliderRow.tones.length] }
        }
      }
      MouseArea {
        anchors.fill: parent
        anchors.margins: -Style.space(8)
        cursorShape: Qt.PointingHandCursor
        function set(mx) { sliderRow.moved(Math.max(0, Math.min(1, (mx - Style.space(8)) / track.width))) }
        onPressed: function(mouse) { set(mouse.x) }
        onPositionChanged: function(mouse) { if (pressed) set(mouse.x) }
      }
    }

    Text {
      id: pct
      textFormat: Text.PlainText
      anchors.right: chev.left
      anchors.verticalCenter: parent.verticalCenter
      width: Style.space(40)
      horizontalAlignment: Text.AlignRight
      text: Commons.I18n.formatNumber(Math.round(sliderRow.value * 100)) + "%"
      color: root.fg
      font.family: Style.font.family
      font.pixelSize: Style.font.bodySmall
    }
    Rectangle {
      id: chev
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      width: sliderRow.detail ? Style.space(26) : 0
      height: Style.space(26)
      radius: height / 2
      visible: sliderRow.detail
      color: Util.alpha(root.fg, sliderChevHover.hovered ? 0.12 : 0)
      Text {
        anchors.centerIn: parent
        textFormat: Text.PlainText
        text: root.glyph(0xf0142)
        color: root.fg
        font.family: Style.font.family
        font.pixelSize: Style.font.body
      }
      HoverHandler { id: sliderChevHover; cursorShape: Qt.PointingHandCursor }
      MouseArea { anchors.fill: parent; onClicked: sliderRow.detailClicked() }
    }
  }
}
