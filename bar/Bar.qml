// [cabeçalho] Bar.qml — Barra superior (uma por monitor) + todos os popups dela.
// Estrutura: Variants → PanelWindow `barWin` (a barra) → seções esquerda/centro/direita;
// `popupLayer` = camada overlay em tela cheia onde os BarPopup aparecem (clique fora fecha).
// Novo popup: crie um BarPopup dentro de `popupRoot` e adicione `<id>.visible` no `visible` do popupLayer.
// IPC: `quickshell ipc call bar toggle | popup <nome> | settings`.
// Depende de: SystemInfo, Weather, Time, Pomodoro, GameMode, KeyboardLayout, BarSettings, Config,
// NotificationService (../notifications). Usado em: shell.qml.

import Quickshell
import QtQuick
import QtQuick.Layouts
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Widgets
import Quickshell.Services.SystemTray
import Quickshell.Io
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire
import "../notifications"
import "../battery"
import "../wslayout"
Scope {
  id: root
  property var theme: DefaultTheme {}
  property string font: Config.font
  property bool barVisible: true
  signal popupRequested(string name)

  // MPRIS active player
  // player picked by hand in the mini-player (kept while it exists)
  property var manualPlayer: null
  property var activePlayer: {
    const players = Mpris.players.values;
    if (!players || players.length === 0) return null;
    if (manualPlayer && players.indexOf(manualPlayer) >= 0) return manualPlayer;
    for (const p of players) {
      if (p.playbackState === MprisPlaybackState.Playing) return p;
    }
    return players[0];
  }

  IpcHandler {
    target: "bar"
    function toggle(): void { root.barVisible = !root.barVisible; }
    // e.g. `quickshell ipc call bar popup calendar` (calendar|volume|network|updates|weather|cpu|ram|gpu|notifications|media|pomodoro)
    function popup(name: string): void { root.popupRequested(name); }
    // `quickshell ipc call bar settings` opens the customization menu
    function settings(): void { root.popupRequested("settings"); }
  }

  PwObjectTracker {
    objects: [Pipewire.defaultAudioSink, Pipewire.defaultAudioSource]
  }

  // Brightness state
  property real brightnessValue: 0
  property real brightnessMax: 1

  FileView {
    id: brightnessFile
    path: ""
    watchChanges: true
    onFileChanged: brightnessReadProc.running = true
  }

  Process {
    id: brightnessReadProc
    command: ["brightnessctl", "get"]
    running: false
    stdout: StdioCollector {
      onStreamFinished: {
        const val = parseInt(text.trim());
        if (!isNaN(val) && root.brightnessMax > 0)
          root.brightnessValue = val / root.brightnessMax;
      }
    }
  }

  Process {
    id: brightnessSetProc
    running: false
  }

  Process {
    id: backlightDiscovery
    command: ["sh", "-c", "p=$(ls -d /sys/class/backlight/*/brightness 2>/dev/null | head -1); [ -n \"$p\" ] && echo \"$p\" && cat \"${p%brightness}max_brightness\""]
    running: true
    stdout: StdioCollector {
      onStreamFinished: {
        const lines = text.trim().split("\n");
        if (lines.length >= 2) {
          const max = parseInt(lines[1]);
          if (!isNaN(max) && max > 0) root.brightnessMax = max;
          brightnessFile.path = lines[0];
          brightnessReadProc.running = true;
        }
      }
    }
  }

  Variants {
    model: Quickshell.screens

    PanelWindow {
      id: barWin
      required property var modelData
      screen: modelData
      visible: root.barVisible

      // which popup is open on this screen: "", "calendar", "volume", "network", "updates", "weather"
      property string openPopup: ""

      // ---- per-monitor workspaces (split-monitor-workspaces) ----
      readonly property int wsPerMonitor: 5
      readonly property var hyprMonitor: Hyprland.monitorFor(modelData)
      readonly property var monitorWorkspaces: Hyprland.workspaces.values.filter(w => w.id > 0 && w.monitor === hyprMonitor)
      // first global id of this monitor's block (1 for the 1st monitor, 6 for the 2nd...)
      readonly property int wsBase: {
        let min = 0;
        for (const w of monitorWorkspaces) if (min === 0 || w.id < min) min = w.id;
        if (min === 0 && hyprMonitor && hyprMonitor.activeWorkspace) min = hyprMonitor.activeWorkspace.id;
        return min > 0 ? Math.floor((min - 1) / wsPerMonitor) * wsPerMonitor : 0;
      }
      function workspaceById(id) {
        const all = Hyprland.workspaces.values;
        for (const w of all) if (w.id === id) return w;
        return null;
      }
      function togglePopup(name) { openPopup = (openPopup === name) ? "" : name; }

      Connections {
        target: root
        function onPopupRequested(name) {
          const fm = Hyprland.focusedMonitor;
          if (!fm || fm.name === barWin.modelData.name) barWin.togglePopup(name);
        }
      }

      anchors {
        top: !BarSettings.atBottom
        bottom: BarSettings.atBottom
        left: true
        right: true
      }

      implicitHeight: BarSettings.windowHeight
      color: "transparent"
      WlrLayershell.namespace: "quickshell-bar"
      // clicks in the transparent gap around the floating bar go to the windows below
      mask: Region { item: barBg }

      Rectangle {
        id: barBg
        anchors.fill: parent
        anchors.topMargin: BarSettings.atBottom ? 0 : BarSettings.edgeGap
        anchors.bottomMargin: BarSettings.atBottom ? BarSettings.edgeGap : 0
        anchors.leftMargin: BarSettings.sideGap
        anchors.rightMargin: BarSettings.sideGap
        radius: BarSettings.radius
        color: Qt.rgba(root.theme.bgBase.r, root.theme.bgBase.g, root.theme.bgBase.b, BarSettings.opacity)
        border.width: 1
        border.color: Qt.rgba(root.theme.bgBorder.r, root.theme.bgBorder.g, root.theme.bgBorder.b, 0.9)
        Behavior on color { ColorAnimation { duration: 200 } }

      // right-click on an empty part of the bar: customization menu
      MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.RightButton
        onClicked: barWin.togglePopup("settings")
      }

      Item {
        anchors.fill: parent
        anchors.leftMargin: 6
        anchors.rightMargin: 6

        // Left section: Time + Workspaces + Now Playing
        Row {
          id: leftSection
          anchors.left: parent.left
          anchors.verticalCenter: parent.verticalCenter
          spacing: 8

          // Time (click: calendar)
          Pill {
            id: clockPill
            theme: root.theme
            visible: BarSettings.showClock
            hPadding: 8
            spacing: 8
            active: barWin.openPopup === "calendar"
            onClicked: barWin.togglePopup("calendar")

            Text {
              anchors.verticalCenter: parent.verticalCenter
              text: ""
              color: root.theme.accentPrimary
              font.pixelSize: BarSettings.px(14)
              font.family: root.font
            }
            Text {
              anchors.verticalCenter: parent.verticalCenter
              text: Time.timeString
              color: root.theme.textPrimary
              font.pixelSize: BarSettings.px(12)
              font.family: root.font
              font.bold: true
            }
            Text {
              anchors.verticalCenter: parent.verticalCenter
              visible: text !== ""
              text: Time.dateString
              color: root.theme.textSecondary
              font.pixelSize: BarSettings.px(12)
              font.family: root.font
            }
          }

          // Workspaces (split-monitor-workspaces: 5 per monitor, numbered 1-5 locally)
          Row {
            visible: BarSettings.showWorkspaces
            spacing: 4

            Repeater {
              model: barWin.wsPerMonitor

              Rectangle {
                id: wsPill
                required property int index
                readonly property int wsId: barWin.wsBase + index + 1
                readonly property var ws: barWin.workspaceById(wsId)
                readonly property bool isActive: ws !== null && barWin.hyprMonitor !== null
                  && barWin.hyprMonitor.activeWorkspace !== null && barWin.hyprMonitor.activeWorkspace.id === wsId
                readonly property bool monitorFocused: Hyprland.focusedMonitor !== null && Hyprland.focusedMonitor === barWin.hyprMonitor
                readonly property bool occupied: ws !== null && ws.toplevels.values.length > 0
                readonly property bool urgent: ws !== null && ws.urgent
                property bool urgentBlink: false
                readonly property color _accent: root.theme.accentPrimary

                Accessible.role: Accessible.Button
                Accessible.name: "Workspace " + (index + 1) + (isActive ? ", active" : "") + (occupied ? ", occupied" : ", empty") + (urgent ? ", urgent" : "")

                width: isActive ? BarSettings.px(32) : BarSettings.pillHeight
                height: BarSettings.pillHeight
                radius: height / 2
                color: isActive ? (monitorFocused ? _accent : Qt.tint(root.theme.bgSurface, Qt.rgba(_accent.r, _accent.g, _accent.b, 0.55))) :
                       urgent && urgentBlink ? root.theme.accentRed :
                       wsMouse.containsMouse ? Qt.tint(root.theme.bgSurface, Qt.rgba(_accent.r, _accent.g, _accent.b, 0.15)) :
                       occupied ? root.theme.bgSurface :
                       Qt.rgba(root.theme.bgSurface.r, root.theme.bgSurface.g, root.theme.bgSurface.b, 0.35)
                border.width: 1
                border.color: isActive ? _accent : occupied ? root.theme.bgBorder : Qt.rgba(root.theme.bgBorder.r, root.theme.bgBorder.g, root.theme.bgBorder.b, 0.5)

                Behavior on color { ColorAnimation { duration: 150 } }
                Behavior on border.color { ColorAnimation { duration: 150 } }
                Behavior on width { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

                SequentialAnimation {
                  loops: Animation.Infinite
                  running: wsPill.urgent && !wsPill.isActive

                  PropertyAction { target: wsPill; property: "urgentBlink"; value: true }
                  PauseAnimation { duration: 500 }
                  PropertyAction { target: wsPill; property: "urgentBlink"; value: false }
                  PauseAnimation { duration: 500 }

                  onStopped: wsPill.urgentBlink = false
                }

                Text {
                  anchors.centerIn: parent
                  anchors.verticalCenterOffset: wsPill.occupied && !wsPill.isActive ? -2 : 0
                  text: wsPill.index + 1
                  color: wsPill.isActive ? (wsPill.monitorFocused ? root.theme.bgBase : root.theme.textPrimary)
                       : wsPill.occupied ? root.theme.textPrimary : root.theme.textMuted
                  font.pixelSize: BarSettings.px(11)
                  font.family: root.font
                  font.bold: wsPill.isActive || wsPill.occupied
                }

                // small dot = workspace has windows
                Rectangle {
                  visible: wsPill.occupied && !wsPill.isActive
                  anchors.horizontalCenter: parent.horizontalCenter
                  anchors.bottom: parent.bottom
                  anchors.bottomMargin: 3
                  width: 4; height: 4; radius: 2
                  color: root.theme.accentPrimary
                }

                MouseArea {
                  id: wsMouse
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  // Hyprland Lua config: dispatch through hl.dsp.focus by global id
                  onClicked: Hyprland.dispatch('hl.dsp.focus({ workspace = "' + wsPill.wsId + '" })')
                }
              }
            }
          }

          // Música tocando: clique esquerdo = play/pause, direito = abre o mini player,
          // meio = próxima faixa, roda = volume do player.
          // (O MouseArea da Pill aceita o botão direito, então o clique direito aqui
          //  NÃO chega no "botão direito na barra vazia" que abre as configurações.)
          Pill {
            id: mediaPill
            theme: root.theme
            hPadding: 8
            visible: BarSettings.showMedia && root.activePlayer !== null
            active: barWin.openPopup === "media"
            onWheeled: (wheel) => {
              const p = root.activePlayer;
              if (!p || !p.volumeSupported) return;
              p.volume = Math.max(0, Math.min(1, p.volume + (wheel.angleDelta.y > 0 ? 0.05 : -0.05)));
            }

            Accessible.role: Accessible.Button
            Accessible.name: {
              if (!root.activePlayer) return "No media";
              const artist = root.activePlayer.trackArtist || "";
              const title = root.activePlayer.trackTitle || "";
              return "Now playing: " + (artist ? artist + " - " : "") + title;
            }

            onClicked: (mouse) => {
              if (!root.activePlayer) return;
              if (mouse.button === Qt.RightButton) barWin.togglePopup("media");
              else if (mouse.button === Qt.MiddleButton) { if (root.activePlayer.canGoNext) root.activePlayer.next(); }
              else root.activePlayer.togglePlaying();
            }

            Text {
              anchors.verticalCenter: parent.verticalCenter
              text: root.activePlayer && root.activePlayer.isPlaying ? "󰏤" : "󰐊"
              color: root.theme.accentPrimary
              font.pixelSize: BarSettings.px(14)
              font.family: root.font
            }

            Text {
              anchors.verticalCenter: parent.verticalCenter
              text: {
                if (!root.activePlayer) return "";
                const artist = root.activePlayer.trackArtist || "";
                const title = root.activePlayer.trackTitle || "";
                return artist ? artist + " - " + title : title;
              }
              color: root.theme.textPrimary
              font.pixelSize: BarSettings.px(11)
              font.family: root.font
              elide: Text.ElideRight
              width: Math.min(implicitWidth, barWin.width < 1800 ? 150 : 200)
            }
          }
        }

        // Center section: Window Title (truly centered in bar)
        Item {
          anchors.centerIn: parent
          visible: BarSettings.showTitle
          height: parent.height
          width: Math.max(0, parent.width - 2 * Math.max(leftSection.width, rightSection.width) - 32)

          Text {
            Accessible.role: Accessible.StaticText
            Accessible.name: "Active window: " + text
            text: Hyprland.activeToplevel ? Hyprland.activeToplevel.title : ""
            color: root.theme.textPrimary
            font.pixelSize: BarSettings.px(13)
            font.family: root.font
            elide: Text.ElideRight
            width: Math.min(implicitWidth, parent.width)
            anchors.centerIn: parent
          }
        }

        // Right section
        Row {
          id: rightSection
          anchors.right: parent.right
          anchors.verticalCenter: parent.verticalCenter
          spacing: 8

          // Weather (hidden until the first result / cache is available)
          Pill {
            id: weatherPill
            theme: root.theme
            visible: BarSettings.showWeather && Weather.available
            active: barWin.openPopup === "weather"
            onClicked: barWin.togglePopup("weather")
            Accessible.role: Accessible.Button
            Accessible.name: "Clima: " + Weather.current.temp + " graus, " + Weather.desc(Weather.current.code)

            Text {
              anchors.verticalCenter: parent.verticalCenter
              text: Weather.icon(Weather.current.code, Weather.current.isDay)
              color: {
                const k = Weather.kind(Weather.current.code);
                return k === "sun" ? (Weather.current.isDay ? root.theme.accentOrange : root.theme.textPrimary)
                     : k === "rain" ? root.theme.accentCyan : k === "storm" ? root.theme.accentPrimary : root.theme.textSecondary;
              }
              font.pixelSize: BarSettings.px(14)
              font.family: Config.iconFont
            }
            Text {
              anchors.verticalCenter: parent.verticalCenter
              text: Weather.current.temp + "°"
              color: root.theme.textPrimary
              font.pixelSize: BarSettings.px(11)
              font.family: root.font
            }
          }

          // Updates (left: list, right: check again)
          Pill {
            id: updatesPill
            theme: root.theme
            visible: BarSettings.showUpdates && SystemInfo.updatesChecked && (SystemInfo.totalUpdates > 0 || SystemInfo.updatesToolMissing)
            active: barWin.openPopup === "updates"
            onClicked: (mouse) => {
              if (mouse.button === Qt.RightButton) SystemInfo.refreshUpdates();
              else barWin.togglePopup("updates");
            }
            Accessible.role: Accessible.Button
            Accessible.name: "Atualizações: " + SystemInfo.totalUpdates

            Text {
              anchors.verticalCenter: parent.verticalCenter
              text: SystemInfo.updatesRunning ? "󰑓" : "󰏔"
              color: SystemInfo.totalUpdates > 50 ? root.theme.accentOrange : root.theme.accentCyan
              font.pixelSize: BarSettings.px(14)
              font.family: root.font
            }
            Text {
              anchors.verticalCenter: parent.verticalCenter
              text: SystemInfo.updatesToolMissing && SystemInfo.totalUpdates === 0 ? "?" : SystemInfo.totalUpdates
              color: root.theme.textPrimary
              font.pixelSize: BarSettings.px(11)
              font.family: root.font
            }
          }

          // Volume (left: popup, right/middle: mute, wheel: +-5%)
          Pill {
            id: volPill
            theme: root.theme
            visible: BarSettings.showVolume && !BarSettings.ccHides
            hPadding: 6
            active: barWin.openPopup === "volume"

            Accessible.role: Accessible.Button
            Accessible.name: {
              const sink = Pipewire.defaultAudioSink;
              if (!sink || !sink.audio) return "Volume";
              if (sink.audio.muted) return "Volume: muted";
              return "Volume: " + Math.round(sink.audio.volume * 100) + "%";
            }

            onClicked: (mouse) => {
              if (mouse.button === Qt.LeftButton) { barWin.togglePopup("volume"); return; }
              const sink = Pipewire.defaultAudioSink;
              if (sink && sink.audio) sink.audio.muted = !sink.audio.muted;
            }
            onWheeled: (wheel) => {
              const sink = Pipewire.defaultAudioSink;
              if (!sink || !sink.audio) return;
              const delta = wheel.angleDelta.y > 0 ? 0.05 : -0.05;
              sink.audio.volume = Math.max(0, Math.min(1.5, sink.audio.volume + delta));
            }

            Text {
              anchors.verticalCenter: parent.verticalCenter
              text: {
                const sink = Pipewire.defaultAudioSink;
                if (!sink || !sink.audio || sink.audio.muted || sink.audio.volume <= 0) return "󰖁";
                if (sink.audio.volume < 0.33) return "󰕿";
                if (sink.audio.volume < 0.66) return "󰖀";
                return "󰕾";
              }
              color: {
                const sink = Pipewire.defaultAudioSink;
                if (!sink || !sink.audio || sink.audio.muted) return root.theme.textMuted;
                return root.theme.accentPrimary;
              }
              font.pixelSize: BarSettings.px(14)
              font.family: root.font
            }

            Text {
              anchors.verticalCenter: parent.verticalCenter
              text: {
                const sink = Pipewire.defaultAudioSink;
                if (!sink || !sink.audio) return "–";
                if (sink.audio.muted) return "Mute";
                return Math.round(sink.audio.volume * 100) + "%";
              }
              color: root.theme.textPrimary
              font.pixelSize: BarSettings.px(11)
              font.family: root.font
            }
          }

          // System Info
          Row {
            id: sysInfo
            spacing: 4

            // CPU (click: details)
            Pill {
              id: cpuPill
              theme: root.theme
              visible: BarSettings.showCpu
              hPadding: 6
              active: barWin.openPopup === "cpu"
              onClicked: barWin.togglePopup("cpu")
              Accessible.role: Accessible.StaticText
              Accessible.name: "CPU: " + SystemInfo.cpuUsage

              Text {
                anchors.verticalCenter: parent.verticalCenter
                text: ""  // nf-oct-cpu
                color: root.theme.accentCyan
                font.pixelSize: BarSettings.px(14)
                font.family: Config.iconFont
              }
              Text {
                anchors.verticalCenter: parent.verticalCenter
                text: SystemInfo.cpuUsage
                color: root.theme.textPrimary
                font.pixelSize: BarSettings.px(11)
                font.family: root.font
              }
            }

            // RAM (click: details)
            Pill {
              id: ramPill
              theme: root.theme
              visible: BarSettings.showRam
              hPadding: 6
              active: barWin.openPopup === "ram"
              onClicked: barWin.togglePopup("ram")
              Accessible.role: Accessible.StaticText
              Accessible.name: "RAM: " + SystemInfo.memoryUsage

              Text {
                anchors.verticalCenter: parent.verticalCenter
                text: ""  // nf-fa-memory (RAM stick)
                color: root.theme.accentGreen
                font.pixelSize: BarSettings.px(14)
                font.family: Config.iconFont
              }
              Text {
                anchors.verticalCenter: parent.verticalCenter
                text: SystemInfo.memoryUsage
                color: root.theme.textPrimary
                font.pixelSize: BarSettings.px(11)
                font.family: root.font
              }
            }

            // GPU (click: details)
            Pill {
              id: gpuPill
              theme: root.theme
              hPadding: 6
              visible: BarSettings.showGpu && SystemInfo.gpuAvailable
              active: barWin.openPopup === "gpu"
              onClicked: barWin.togglePopup("gpu")
              Accessible.role: Accessible.Button
              Accessible.name: "GPU: " + SystemInfo.gpuBusy + "%"

              Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "󰢮"
                color: root.theme.accentPrimary
                font.pixelSize: BarSettings.px(14)
                font.family: Config.iconFont
              }
              Text {
                anchors.verticalCenter: parent.verticalCenter
                text: SystemInfo.gpuBusy + "%"
                color: root.theme.textPrimary
                font.pixelSize: BarSettings.px(11)
                font.family: root.font
              }
            }

            // Disk (/)
            Pill {
              theme: root.theme
              hPadding: 6
              interactive: false
              visible: BarSettings.showDisk && SystemInfo.diskUsage !== ""
              Accessible.role: Accessible.StaticText
              Accessible.name: "Disco: " + SystemInfo.diskDetail

              Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "󰋊"
                color: parseInt(SystemInfo.diskUsage) >= 90 ? root.theme.accentRed : root.theme.accentOrange
                font.pixelSize: BarSettings.px(14)
                font.family: root.font
              }
              Text {
                anchors.verticalCenter: parent.verticalCenter
                text: SystemInfo.diskUsage
                color: root.theme.textPrimary
                font.pixelSize: BarSettings.px(11)
                font.family: root.font
              }
            }

            // Rede (clique: detalhes). O que aparece é configurável em ⚙ → Módulos → "Pílula de rede"
            // (BarSettings.netShow*). Se for só o ícone, esta pílula some e o ícone vai pro grupo
            // de botões rápidos (netBtn, mais abaixo).
            Pill {
              id: netPill
              theme: root.theme
              visible: BarSettings.showNetwork && !BarSettings.ccHides && !BarSettings.netIconOnly
              hPadding: 6
              active: barWin.openPopup === "network"
              onClicked: barWin.togglePopup("network")
              Accessible.role: Accessible.Button
              Accessible.name: {
                if (SystemInfo.networkType === "ethernet") return "Network: Ethernet"
                if (SystemInfo.networkType === "wifi") return "Network: WiFi " + SystemInfo.networkInfo
                return "Network: Disconnected"
              }

              readonly property bool online: SystemInfo.networkType !== "disconnected"

              Text {
                anchors.verticalCenter: parent.verticalCenter
                visible: BarSettings.netShowIcon
                text: SystemInfo.networkIcon
                color: netPill.online ? root.theme.accentGreen : root.theme.textMuted
                font.pixelSize: BarSettings.px(14)
                font.family: root.font
              }
              // nome: SSID no Wi-Fi, interface (ex.: enp3s0) no cabo, "Sem rede" desconectado
              Text {
                anchors.verticalCenter: parent.verticalCenter
                visible: BarSettings.netShowName
                text: !netPill.online ? "Sem rede"
                      : SystemInfo.networkType === "wifi" ? SystemInfo.networkInfo
                      : (NetSpeed.iface || SystemInfo.networkInfo)
                color: netPill.online ? root.theme.textPrimary : root.theme.textMuted
                font.pixelSize: BarSettings.px(11)
                font.family: root.font
              }
              Text {
                anchors.verticalCenter: parent.verticalCenter
                visible: BarSettings.netShowIp && netPill.online && SystemInfo.networkIp !== ""
                text: SystemInfo.networkIp
                color: root.theme.textSecondary
                font.pixelSize: BarSettings.px(10)
                font.family: root.font
              }
              // velocidade ao vivo (NetSpeed.qml). Largura fixa (medida com o maior texto possível)
              // pra barra não "pular" quando o número muda.
              TextMetrics {
                id: netRateMetrics
                text: BarSettings.netUnitFull ? "↓ 999 KB/s" : "↓ 999K"
                font.pixelSize: BarSettings.px(10); font.family: root.font
              }
              Repeater {
                model: {
                  if (!netPill.online) return [];
                  const r = [];
                  if (BarSettings.netShowDown) r.push(["↓", "down", root.theme.accentGreen]);
                  if (BarSettings.netShowUp) r.push(["↑", "up", root.theme.accentPrimary]);
                  return r;
                }
                Text {
                  required property var modelData
                  readonly property real rate: modelData[1] === "down" ? NetSpeed.down : NetSpeed.up
                  anchors.verticalCenter: parent.verticalCenter
                  width: netRateMetrics.width + 2
                  horizontalAlignment: Text.AlignRight
                  text: modelData[0] + " " + (BarSettings.netUnitFull ? NetSpeed.fmtRate(rate) : NetSpeed.fmtShort(rate))
                  color: rate > 1024 ? modelData[2] : root.theme.textSecondary
                  font.pixelSize: BarSettings.px(10)
                  font.family: root.font
                }
              }
            }

            // Temperature
            Pill {
              theme: root.theme
              hPadding: 6
              interactive: false
              visible: BarSettings.showTemp
              Accessible.role: Accessible.StaticText
              Accessible.name: "Temperature: " + SystemInfo.temperature

              Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "󰔏"
                color: root.theme.accentRed
                font.pixelSize: BarSettings.px(14)
                font.family: root.font
              }
              Text {
                anchors.verticalCenter: parent.verticalCenter
                text: SystemInfo.temperature
                color: root.theme.textPrimary
                font.pixelSize: BarSettings.px(11)
                font.family: root.font
              }
            }
          }

          // Bateria (battery/Battery.qml) — só aparece se houver bateria (notebook)
          Pill {
            id: batteryPill
            theme: root.theme
            hPadding: 6
            interactive: false
            visible: BarSettings.showBattery && Battery.present
            Accessible.role: Accessible.StaticText
            Accessible.name: "Bateria: " + Battery.pct + "%, " + Battery.stateText + (Battery.timeText ? ", " + Battery.timeText : "")

            Text {
              anchors.verticalCenter: parent.verticalCenter
              text: Battery.icon
              color: Battery.charging || Battery.full ? root.theme.accentGreen
                   : Battery.level === "critical" ? root.theme.batteryCritical
                   : Battery.level === "low" ? root.theme.batteryWarning : root.theme.batteryGood
              font.pixelSize: BarSettings.px(14)
              font.family: Config.iconFont
            }
            Text {
              anchors.verticalCenter: parent.verticalCenter
              text: Battery.pct + "%" + (Battery.timeText && !Battery.full ? " · " + Battery.timeText : "")
              color: Battery.level === "critical" && !Battery.charging ? root.theme.batteryCritical : root.theme.textPrimary
              font.pixelSize: BarSettings.px(11)
              font.family: root.font
            }
          }

          // Quick toggles group (compact icons)
          Rectangle {
            id: quickGroup
            height: BarSettings.pillHeight
            width: quickRow.implicitWidth + 6
            radius: height / 2
            color: root.theme.bgSurface
            border.width: 1
            border.color: root.theme.bgBorder
            Behavior on width { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

            Row {
              id: quickRow
              anchors.centerIn: parent
              spacing: 2

              // Microphone (left: mute, wheel: volume, right: audio popup)
              QuickButton {
                id: micBtn
                theme: root.theme
                readonly property var src: Pipewire.defaultAudioSource
                readonly property bool ok: src !== null && src.audio !== null
                readonly property bool muted: !ok || src.audio.muted
                visible: BarSettings.showMic && src !== null && !BarSettings.ccHides
                icon: muted ? "󰍭" : "󰍬"
                iconColor: muted ? root.theme.accentRed : root.theme.accentGreen
                active: muted && ok
                Accessible.role: Accessible.Button
                Accessible.name: muted ? "Microfone mudo" : "Microfone ativo"
                onClicked: (mouse) => {
                  if (mouse.button === Qt.RightButton) { barWin.togglePopup("volume"); return; }
                  if (ok) src.audio.muted = !src.audio.muted;
                }
                onWheeled: (wheel) => {
                  if (!ok) return;
                  src.audio.muted = false;
                  src.audio.volume = Math.max(0, Math.min(1, src.audio.volume + (wheel.angleDelta.y > 0 ? 0.05 : -0.05)));
                }
              }

              // Pomodoro (left: start/pause, right: popup, middle: reset)
              QuickButton {
                id: pomoBtn
                theme: root.theme
                visible: BarSettings.showPomodoro
                icon: Pomodoro.running ? "󱎫" : "󰔛"
                label: Pomodoro.mode === "idle" ? "" : Pomodoro.timeString
                iconColor: Pomodoro.mode === "focus" ? root.theme.accentOrange
                         : (Pomodoro.mode === "short" || Pomodoro.mode === "long") ? root.theme.accentGreen
                         : root.theme.textSecondary
                active: barWin.openPopup === "pomodoro"
                Accessible.role: Accessible.Button
                Accessible.name: "Pomodoro: " + Pomodoro.modeLabel + " " + Pomodoro.timeString
                onClicked: (mouse) => {
                  if (mouse.button === Qt.RightButton) barWin.togglePopup("pomodoro");
                  else if (mouse.button === Qt.MiddleButton) Pomodoro.reset();
                  else Pomodoro.toggle();
                }
              }

              // Game mode (click: toggle)
              QuickButton {
                id: gameBtn
                theme: root.theme
                visible: BarSettings.showGameMode && !BarSettings.ccHides
                icon: "󰊗"
                iconColor: GameMode.enabled ? root.theme.accentGreen : root.theme.textSecondary
                active: GameMode.enabled
                opacity: GameMode.busy ? 0.5 : 1
                Accessible.role: Accessible.Button
                Accessible.name: GameMode.enabled ? "Modo jogo ligado" : "Modo jogo desligado"
                onClicked: GameMode.toggle()
              }


              // Notifications (left: history, right: Não perturbe)
              QuickButton {
                id: notifBtn
                theme: root.theme
                visible: BarSettings.showNotifications
                icon: NotificationService.doNotDisturb ? "󰂛" : "󰂚"
                iconColor: NotificationService.doNotDisturb ? root.theme.accentRed : root.theme.textPrimary
                badge: NotificationService.doNotDisturb ? 0 : NotificationService.unread
                active: barWin.openPopup === "notifications"
                Accessible.role: Accessible.Button
                Accessible.name: "Notificações: " + NotificationService.unread + (NotificationService.doNotDisturb ? ", não perturbe" : "")
                onClicked: (mouse) => {
                  if (mouse.button === Qt.RightButton) NotificationService.doNotDisturb = !NotificationService.doNotDisturb;
                  else barWin.togglePopup("notifications");
                }
              }

              // Keyboard layout (left: next layout). Shows "BR" / "US".
              QuickButton {
                id: layoutBtn
                theme: root.theme
                visible: BarSettings.showLayout && KeyboardLayout.shortName !== ""
                icon: ""
                label: KeyboardLayout.shortName
                Accessible.role: Accessible.Button
                Accessible.name: "Layout do teclado: " + KeyboardLayout.name
                onClicked: KeyboardLayout.next()
              }

              // Layout das janelas do workspace deste monitor (wslayout/). Esquerdo: próximo; direito: menu
              QuickButton {
                id: wsLayoutBtn
                theme: root.theme
                readonly property string lay: WsLayout.layoutOfMonitor(barWin.modelData.name)
                visible: BarSettings.showWsLayout && lay !== ""
                icon: WsLayout.iconOf(lay)
                iconColor: root.theme.accentPrimary
                label: BarSettings.wsLayoutName ? WsLayout.shortOf(lay) : ""
                active: barWin.openPopup === "wslayout"
                Accessible.role: Accessible.Button
                Accessible.name: "Layout das janelas: " + WsLayout.nameOf(lay)
                onClicked: (mouse) => {
                  if (mouse.button === Qt.RightButton) barWin.togglePopup("wslayout");
                  else WsLayout.cycle(mouse.button === Qt.MiddleButton ? -1 : 1, WsLayout.wsOfMonitor(barWin.modelData.name));
                }
              }

              // Rede só com ícone (⚙ → Módulos → Pílula de rede com só "Ícone"): mesmo clique da pílula
              QuickButton {
                id: netBtn
                theme: root.theme
                visible: BarSettings.showNetwork && !BarSettings.ccHides && BarSettings.netIconOnly && BarSettings.netShowIcon
                icon: SystemInfo.networkIcon
                iconColor: SystemInfo.networkType === "disconnected" ? root.theme.textMuted : root.theme.accentGreen
                active: barWin.openPopup === "network"
                Accessible.role: Accessible.Button
                Accessible.name: "Rede"
                onClicked: barWin.togglePopup("network")
              }

              // Central de controle (controlcenter/ControlCenter.qml) — abre neste monitor
              QuickButton {
                id: ccBtn
                theme: root.theme
                visible: BarSettings.controlCenter
                icon: "\uf1de"
                iconColor: root.theme.accentPrimary
                active: CCState.open && CCState.screenName === barWin.modelData.name
                Accessible.role: Accessible.Button
                Accessible.name: "Central de controle"
                onClicked: { barWin.openPopup = ""; CCState.toggle(barWin.modelData.name); }
              }

              // Bar settings (always visible so the menu can't be lost)
              QuickButton {
                id: settingsBtn
                theme: root.theme
                icon: "󰒓"
                iconColor: root.theme.textSecondary
                active: barWin.openPopup === "settings"
                Accessible.role: Accessible.Button
                Accessible.name: "Personalizar barra"
                onClicked: barWin.togglePopup("settings")
              }
            }
          }

          // System Tray
          // There's an issue that some tray not display correctly.
          // https://github.com/quickshell-mirror/quickshell/issues/26
          // https://github.com/quickshell-mirror/quickshell/pull/777
          Rectangle {
            implicitHeight: BarSettings.pillHeight
            implicitWidth: trayIcons.implicitWidth + 6
            radius: height / 2
            color: root.theme.bgSurface
            border.width: 1
            border.color: root.theme.bgBorder
            visible: BarSettings.showTray && SystemTray.items.values.length > 0

            RowLayout {
              id: trayIcons
              anchors.centerIn: parent
              spacing: 2

              Repeater {
                model: SystemTray.items

                MouseArea {
                  id: trayDelegate
                  required property SystemTrayItem modelData

                  Accessible.role: Accessible.Button
                  Accessible.name: modelData.tooltipTitle || modelData.title || "System tray item"

                  Layout.preferredWidth: BarSettings.pillHeight
                  Layout.preferredHeight: BarSettings.pillHeight

                  acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton

                  onClicked: (mouse) => {
                    if (mouse.button === Qt.LeftButton) {
                      modelData.activate()
                    } else if (mouse.button === Qt.RightButton) {
                      if (modelData.hasMenu) {
                        menuAnchor.open()
                      }
                    } else if (mouse.button === Qt.MiddleButton) {
                      modelData.secondaryActivate()
                    }
                  }

                  IconImage {
                    anchors.centerIn: parent
                    source: trayDelegate.modelData.icon
                    implicitSize: BarSettings.px(16)
                  }

                  QsMenuAnchor {
                    id: menuAnchor
                    menu: trayDelegate.modelData.menu

                    anchor.window: trayDelegate.QsWindow.window
                    anchor.adjustment: PopupAdjustment.Flip
                    anchor.onAnchoring: {
                      const window = trayDelegate.QsWindow.window;
                      const widgetRect = window.contentItem.mapFromItem(
                        trayDelegate, 0, trayDelegate.height,
                        trayDelegate.width, trayDelegate.height);
                      menuAnchor.anchor.rect = widgetRect;
                    }
                  }
                }
              }
            }
          }
        }
      }
      }

      // ===================== Popups =====================
      // Full-screen transparent overlay on top of everything while a popup is
      // open. Clicks outside the popup card hit the backdrop and close it; the
      // bar strip is cut out of the input mask so bar pills keep working
      // (click another pill to switch, the same pill to close).
      // A camada dos popups só existe enquanto algum está aberto (e some 3s depois de fechar):
      // janela escondida guarda contexto de GPU + todos os popups na memória.
      LazyHold { id: popHold; when: barWin.openPopup !== ""; delay: 3000 }
      LazyLoader {
        active: popHold.active
      PanelWindow {
        id: popupLayer
        screen: barWin.modelData
        visible: barWin.openPopup !== "" || calPopup.visible || volPopup.visible || netPopup.visible || updPopup.visible || weatherPopup.visible || cpuPopup.visible || ramPopup.visible || gpuPopup.visible || notifPopup.visible || mediaPopup.visible || pomoPopup.visible || settingsPopup.visible || wsLayoutPopup.visible
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "quickshell-bar-popup"
        // OnDemand: never grabs the keyboard on open (safe while gaming);
        // after clicking inside a popup, Escape closes it.
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
        anchors { top: true; bottom: true; left: true; right: true }

        mask: Region {
          item: backdrop
          Region { item: barHole; intersection: Intersection.Subtract }
        }

        Item {
          id: barHole
          x: 0
          y: BarSettings.atBottom ? parent.height - height : 0
          width: parent.width
          height: barWin.implicitHeight
        }

        Item {
          id: popupRoot
          anchors.fill: parent
          focus: true
          Keys.onEscapePressed: barWin.openPopup = ""

          MouseArea {
            id: backdrop
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            onPressed: barWin.openPopup = ""
          }


          // ---- Calendar ----
          BarPopup {
            id: calPopup
            theme: root.theme
            anchorItem: clockPill
            barWindow: barWin
            popupWidth: 280
            open: barWin.openPopup === "calendar"
            onCloseRequested: barWin.openPopup = ""

            property int viewMonth: 0
            property int viewYear: 2000
            readonly property int firstDow: new Date(viewYear, viewMonth, 1).getDay()
            readonly property int daysInMonth: new Date(viewYear, viewMonth + 1, 0).getDate()
            readonly property int rows: Math.ceil((firstDow + daysInMonth) / 7)

            function resetToToday() {
              viewMonth = Time.now.getMonth();
              viewYear = Time.now.getFullYear();
            }
            function shiftMonth(n) {
              let m = viewMonth + n, y = viewYear;
              while (m < 0) { m += 12; y--; }
              while (m > 11) { m -= 12; y++; }
              viewMonth = m; viewYear = y;
            }
            onOpenChanged: if (open) resetToToday()
            Component.onCompleted: resetToToday()

            Text {
              width: parent.width
              text: Time.longDateString
              color: root.theme.accentPrimary
              font.pixelSize: 12
              font.family: root.font
              font.bold: true
              horizontalAlignment: Text.AlignHCenter
              wrapMode: Text.WordWrap
            }

            Item {
              width: parent.width
              height: 26

              BarButton {
                theme: root.theme
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: "󰅁"
                onClicked: calPopup.shiftMonth(-1)
              }
              Text {
                anchors.centerIn: parent
                text: Time.monthsLong[calPopup.viewMonth] + " " + calPopup.viewYear
                color: root.theme.textPrimary
                font.pixelSize: 13
                font.family: root.font
                font.bold: true
                MouseArea {
                  anchors.fill: parent
                  cursorShape: Qt.PointingHandCursor
                  onClicked: calPopup.resetToToday()
                }
              }
              BarButton {
                theme: root.theme
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: "󰅂"
                onClicked: calPopup.shiftMonth(1)
              }
            }

            Grid {
              id: calGrid
              columns: 7
              width: parent.width
              readonly property real cell: width / 7

              Repeater {
                model: ["dom", "seg", "ter", "qua", "qui", "sex", "sáb"]
                Text {
                  required property var modelData
                  width: calGrid.cell
                  height: 22
                  text: modelData
                  horizontalAlignment: Text.AlignHCenter
                  verticalAlignment: Text.AlignVCenter
                  color: root.theme.textMuted
                  font.pixelSize: 10
                  font.family: root.font
                }
              }

              Repeater {
                model: calPopup.rows * 7
                Rectangle {
                  required property int index
                  readonly property int day: index - calPopup.firstDow + 1
                  readonly property bool inMonth: day >= 1 && day <= calPopup.daysInMonth
                  readonly property bool isToday: inMonth
                    && calPopup.viewYear === Time.now.getFullYear()
                    && calPopup.viewMonth === Time.now.getMonth()
                    && day === Time.now.getDate()
                  width: calGrid.cell
                  height: 30
                  radius: 8
                  color: isToday ? root.theme.accentPrimary : "transparent"

                  Text {
                    anchors.centerIn: parent
                    text: new Date(calPopup.viewYear, calPopup.viewMonth, parent.day).getDate()
                    color: parent.isToday ? root.theme.bgBase
                         : parent.inMonth ? ((parent.index % 7 === 0) ? root.theme.accentRed : root.theme.textPrimary)
                         : root.theme.textMuted
                    opacity: parent.inMonth ? 1 : 0.45
                    font.pixelSize: 11
                    font.family: root.font
                    font.bold: parent.isToday
                  }
                }
              }
            }

          }

          // ---- Volume ----
          BarPopup {
            id: volPopup
            theme: root.theme
            anchorItem: volPill
            barWindow: barWin
            popupWidth: 300
            open: barWin.openPopup === "volume"
            onCloseRequested: barWin.openPopup = ""

            readonly property var sink: Pipewire.defaultAudioSink
            readonly property bool hasAudio: sink !== null && sink.audio !== null
            readonly property var sinks: Pipewire.nodes.values.filter(n => n.isSink && !n.isStream && n.audio)

            Text {
              width: parent.width
              text: "Saída de áudio"
              color: root.theme.accentPrimary
              font.pixelSize: 12
              font.family: root.font
              font.bold: true
            }
            Text {
              width: parent.width
              text: volPopup.sink ? (volPopup.sink.description || volPopup.sink.nickname || volPopup.sink.name) : "Nenhum dispositivo"
              color: root.theme.textSecondary
              font.pixelSize: 11
              font.family: root.font
              elide: Text.ElideRight
            }

            Item {
              width: parent.width
              height: 26

              BarButton {
                id: muteBtn
                theme: root.theme
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                width: 30
                highlighted: volPopup.hasAudio && volPopup.sink.audio.muted
                text: (!volPopup.hasAudio || volPopup.sink.audio.muted) ? "󰖁" : "󰕾"
                onClicked: if (volPopup.hasAudio) volPopup.sink.audio.muted = !volPopup.sink.audio.muted
              }

              Item {
                id: slider
                anchors.left: muteBtn.right
                anchors.leftMargin: 10
                anchors.right: volPct.left
                anchors.rightMargin: 10
                anchors.verticalCenter: parent.verticalCenter
                height: 20
                readonly property real value: volPopup.hasAudio ? Math.max(0, Math.min(1, volPopup.sink.audio.volume)) : 0
                readonly property bool muted: volPopup.hasAudio && volPopup.sink.audio.muted

                Rectangle {
                  anchors.verticalCenter: parent.verticalCenter
                  width: parent.width
                  height: 6
                  radius: 3
                  color: root.theme.bgSurface
                  border.width: 1
                  border.color: root.theme.bgBorder
                }
                Rectangle {
                  anchors.verticalCenter: parent.verticalCenter
                  width: parent.width * slider.value
                  height: 6
                  radius: 3
                  color: slider.muted ? root.theme.textMuted : root.theme.accentPrimary
                  Behavior on width { enabled: !sliderMouse.pressed; NumberAnimation { duration: 90 } }
                  Behavior on color { ColorAnimation { duration: 140 } }
                }
                Rectangle {
                  x: parent.width * slider.value - width / 2
                  anchors.verticalCenter: parent.verticalCenter
                  width: sliderMouse.pressed || sliderMouse.containsMouse ? 16 : 13
                  height: width
                  radius: width / 2
                  color: root.theme.textPrimary
                  border.width: 2
                  border.color: slider.muted ? root.theme.textMuted : root.theme.accentPrimary
                  Behavior on x { enabled: !sliderMouse.pressed; NumberAnimation { duration: 90 } }
                  Behavior on width { NumberAnimation { duration: 100 } }
                }
                MouseArea {
                  id: sliderMouse
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  function setFrom(x) {
                    if (!volPopup.hasAudio) return;
                    volPopup.sink.audio.muted = false;
                    volPopup.sink.audio.volume = Math.max(0, Math.min(1, x / width));
                  }
                  onPressed: (mouse) => setFrom(mouse.x)
                  onPositionChanged: (mouse) => { if (pressed) setFrom(mouse.x); }
                  onWheel: (wheel) => {
                    if (!volPopup.hasAudio) return;
                    const delta = wheel.angleDelta.y > 0 ? 0.05 : -0.05;
                    volPopup.sink.audio.volume = Math.max(0, Math.min(1.5, volPopup.sink.audio.volume + delta));
                  }
                }
              }

              Text {
                id: volPct
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                width: 40
                horizontalAlignment: Text.AlignRight
                text: volPopup.hasAudio ? Math.round(volPopup.sink.audio.volume * 100) + "%" : "–"
                color: root.theme.textPrimary
                font.pixelSize: 11
                font.family: root.font
              }
            }

            Text {
              width: parent.width
              visible: volPopup.sinks.length > 1
              text: "Dispositivos"
              color: root.theme.textMuted
              font.pixelSize: 10
              font.family: root.font
            }

            Column {
              width: parent.width
              spacing: 4
              visible: volPopup.sinks.length > 1

              Repeater {
                model: volPopup.sinks
                Rectangle {
                  required property var modelData
                  readonly property bool isDefault: volPopup.sink === modelData
                  width: parent.width
                  height: 26
                  radius: 8
                  color: isDefault ? Qt.tint(root.theme.bgSurface, Qt.rgba(root.theme.accentPrimary.r, root.theme.accentPrimary.g, root.theme.accentPrimary.b, 0.2))
                       : devMouse.containsMouse ? root.theme.bgSurface : "transparent"
                  Behavior on color { ColorAnimation { duration: 120 } }

                  Text {
                    anchors.left: parent.left
                    anchors.leftMargin: 8
                    anchors.right: parent.right
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    text: (parent.isDefault ? "󰓃  " : "     ") + (parent.modelData.description || parent.modelData.nickname || parent.modelData.name)
                    color: parent.isDefault ? root.theme.textPrimary : root.theme.textSecondary
                    font.pixelSize: 11
                    font.family: root.font
                    elide: Text.ElideRight
                  }
                  MouseArea {
                    id: devMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Pipewire.preferredDefaultAudioSink = parent.modelData
                  }
                }
              }
            }

            // ---- Microphone (default source) ----
            Rectangle { width: parent.width; height: 1; color: root.theme.bgBorder }
            Text {
              width: parent.width
              text: "Entrada (microfone)"
              color: root.theme.accentPrimary
              font.pixelSize: 12
              font.family: root.font
              font.bold: true
            }
            Text {
              width: parent.width
              readonly property var src: Pipewire.defaultAudioSource
              text: src ? (src.description || src.nickname || src.name) : "Nenhum microfone"
              color: root.theme.textSecondary
              font.pixelSize: 11
              font.family: root.font
              elide: Text.ElideRight
            }
            Item {
              id: micRowItem
              width: parent.width
              height: 26
              readonly property var src: Pipewire.defaultAudioSource
              readonly property bool ok: src !== null && src.audio !== null
              readonly property bool muted: ok && src.audio.muted
              readonly property real value: ok ? Math.max(0, Math.min(1, src.audio.volume)) : 0

              BarButton {
                id: micMuteBtn
                theme: root.theme
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                width: 30
                highlighted: micRowItem.muted
                text: micRowItem.muted || !micRowItem.ok ? "󰍭" : "󰍬"
                onClicked: if (micRowItem.ok) micRowItem.src.audio.muted = !micRowItem.src.audio.muted
              }
              Item {
                anchors.left: micMuteBtn.right
                anchors.leftMargin: 10
                anchors.right: micPct.left
                anchors.rightMargin: 10
                anchors.verticalCenter: parent.verticalCenter
                height: 20
                Rectangle {
                  anchors.verticalCenter: parent.verticalCenter
                  width: parent.width; height: 6; radius: 3
                  color: root.theme.bgSurface
                  border.width: 1
                  border.color: root.theme.bgBorder
                }
                Rectangle {
                  anchors.verticalCenter: parent.verticalCenter
                  width: parent.width * micRowItem.value; height: 6; radius: 3
                  color: micRowItem.muted ? root.theme.textMuted : root.theme.accentGreen
                  Behavior on width { enabled: !micMouse.pressed; NumberAnimation { duration: 90 } }
                }
                Rectangle {
                  x: parent.width * micRowItem.value - width / 2
                  anchors.verticalCenter: parent.verticalCenter
                  width: micMouse.pressed || micMouse.containsMouse ? 16 : 13
                  height: width; radius: width / 2
                  color: root.theme.textPrimary
                  border.width: 2
                  border.color: micRowItem.muted ? root.theme.textMuted : root.theme.accentGreen
                  Behavior on width { NumberAnimation { duration: 100 } }
                }
                MouseArea {
                  id: micMouse
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  function setFrom(x) {
                    if (!micRowItem.ok) return;
                    micRowItem.src.audio.muted = false;
                    micRowItem.src.audio.volume = Math.max(0, Math.min(1, x / width));
                  }
                  onPressed: (mouse) => setFrom(mouse.x)
                  onPositionChanged: (mouse) => { if (pressed) setFrom(mouse.x); }
                }
              }
              Text {
                id: micPct
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                width: 40
                horizontalAlignment: Text.AlignRight
                text: micRowItem.ok ? (micRowItem.muted ? "mudo" : Math.round(micRowItem.src.audio.volume * 100) + "%") : "–"
                color: micRowItem.muted ? root.theme.accentRed : root.theme.textPrimary
                font.pixelSize: 11
                font.family: root.font
              }
            }
            Column {
              id: srcList
              width: parent.width
              spacing: 4
              readonly property var sources: Pipewire.nodes.values.filter(n => !n.isSink && !n.isStream && n.audio)
              visible: sources.length > 1
              Repeater {
                model: srcList.sources
                Rectangle {
                  required property var modelData
                  readonly property bool isDefault: Pipewire.defaultAudioSource === modelData
                  width: srcList.width
                  height: 26
                  radius: 8
                  color: isDefault ? Qt.tint(root.theme.bgSurface, Qt.rgba(root.theme.accentGreen.r, root.theme.accentGreen.g, root.theme.accentGreen.b, 0.2))
                       : srcMouse.containsMouse ? root.theme.bgSurface : "transparent"
                  Behavior on color { ColorAnimation { duration: 120 } }
                  Text {
                    anchors.left: parent.left
                    anchors.leftMargin: 8
                    anchors.right: parent.right
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    text: (parent.isDefault ? "󰍬  " : "     ") + (parent.modelData.description || parent.modelData.nickname || parent.modelData.name)
                    color: parent.isDefault ? root.theme.textPrimary : root.theme.textSecondary
                    font.pixelSize: 11
                    font.family: root.font
                    elide: Text.ElideRight
                  }
                  MouseArea {
                    id: srcMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Pipewire.preferredDefaultAudioSource = parent.modelData
                  }
                }
              }
            }
          }

          // ---- Network ----
          BarPopup {
            id: netPopup
            theme: root.theme
            anchorItem: netPill.visible ? netPill : netBtn
            barWindow: barWin
            popupWidth: 300
            open: barWin.openPopup === "network"
            onCloseRequested: barWin.openPopup = ""

            property var info: ({})
            property var wifi: []
            property bool loading: false

            onOpenChanged: {
              if (open) { loading = true; netDetailProc.running = true; NetSpeed.popupRefs++; }
              else NetSpeed.popupRefs = Math.max(0, NetSpeed.popupRefs - 1);
            }

            function splitNm(line) {
              const out = [];
              let cur = "";
              for (let i = 0; i < line.length; i++) {
                const c = line[i];
                if (c === "\\" && i + 1 < line.length) { cur += line[i + 1]; i++; }
                else if (c === ":") { out.push(cur); cur = ""; }
                else cur += c;
              }
              out.push(cur);
              return out;
            }

            Process {
              id: netDetailProc
              running: false
              command: ["sh", "-c", "l=$(nmcli -t -f DEVICE,TYPE,STATE dev 2>/dev/null | grep ':ethernet:connected$' | head -1); [ -z \"$l\" ] && l=$(nmcli -t -f DEVICE,TYPE,STATE dev 2>/dev/null | grep ':wifi:connected$' | head -1); d=${l%%:*}; if [ -n \"$d\" ]; then echo \"DEV|$d\"; nmcli -t -f GENERAL.TYPE,GENERAL.CONNECTION,GENERAL.HWADDR,IP4.ADDRESS,IP4.GATEWAY,IP4.DNS,IP6.ADDRESS dev show \"$d\" 2>/dev/null | sed 's/:/|/'; fi; echo '@@WIFI'; nmcli -t -f IN-USE,SIGNAL,SECURITY,SSID dev wifi list 2>/dev/null; true"]
              stdout: StdioCollector {
                onStreamFinished: {
                  const info = {}, wifi = [];
                  let inWifi = false;
                  const seen = {};
                  for (const raw of text.split("\n")) {
                    const line = raw.trim();
                    if (!line) continue;
                    if (line === "@@WIFI") { inWifi = true; continue; }
                    if (!inWifi) {
                      const p = line.indexOf("|");
                      if (p < 0) continue;
                      const key = line.substring(0, p).replace(/\[\d+\]$/, "");
                      const val = line.substring(p + 1).replace(/\\:/g, ":");
                      if (!val || val === "--") continue;
                      if (info[key]) info[key] += ", " + val; else info[key] = val;
                    } else {
                      const f = netPopup.splitNm(raw);
                      if (f.length < 4) continue;
                      const ssid = f.slice(3).join(":");
                      if (!ssid || seen[ssid]) continue;
                      seen[ssid] = true;
                      wifi.push({ inUse: f[0].trim() === "*", signal: parseInt(f[1]) || 0, secure: f[2] !== "" && f[2] !== "--", ssid: ssid });
                    }
                  }
                  wifi.sort((a, b) => (b.inUse - a.inUse) || (b.signal - a.signal));
                  netPopup.info = info;
                  netPopup.wifi = wifi.slice(0, 8);
                  netPopup.loading = false;
                }
              }
              onExited: netPopup.loading = false
            }

            Row {
              width: parent.width
              spacing: 8
              Text {
                anchors.verticalCenter: parent.verticalCenter
                text: SystemInfo.networkIcon
                color: SystemInfo.networkType === "disconnected" ? root.theme.textMuted : root.theme.accentGreen
                font.pixelSize: 18
                font.family: root.font
              }
              Column {
                anchors.verticalCenter: parent.verticalCenter
                Text {
                  text: netPopup.info["GENERAL.CONNECTION"] || (SystemInfo.networkType === "disconnected" ? "Desconectado" : SystemInfo.networkInfo)
                  color: root.theme.textPrimary
                  font.pixelSize: 12
                  font.family: root.font
                  font.bold: true
                }
                Text {
                  text: {
                    const t = netPopup.info["GENERAL.TYPE"] || SystemInfo.networkType;
                    const name = t === "ethernet" ? "Cabo (Ethernet)" : t === "wifi" ? "Wi-Fi" : t;
                    return name + (netPopup.info["DEV"] ? " · " + netPopup.info["DEV"] : "");
                  }
                  color: root.theme.textSecondary
                  font.pixelSize: 10
                  font.family: root.font
                }
              }
            }

            Column {
              width: parent.width
              spacing: 3
              Repeater {
                model: [
                  ["IPv4", netPopup.info["IP4.ADDRESS"]],
                  ["Gateway", netPopup.info["IP4.GATEWAY"]],
                  ["DNS", netPopup.info["IP4.DNS"]],
                  ["IPv6", netPopup.info["IP6.ADDRESS"] ? netPopup.info["IP6.ADDRESS"].split(", ")[0] : ""],
                  ["MAC", netPopup.info["GENERAL.HWADDR"]]
                ].filter(r => r[1])
                Item {
                  required property var modelData
                  width: parent.width
                  height: 16
                  Text {
                    text: parent.modelData[0]
                    color: root.theme.textMuted
                    font.pixelSize: 10
                    font.family: root.font
                  }
                  Text {
                    anchors.right: parent.right
                    width: parent.width - 70
                    horizontalAlignment: Text.AlignRight
                    elide: Text.ElideLeft
                    text: parent.modelData[1]
                    color: root.theme.textPrimary
                    font.pixelSize: 10
                    font.family: root.font
                  }
                }
              }
            }

            Rectangle { width: parent.width; height: 1; color: root.theme.bgBorder }

            // ---- Uso da rede (NetSpeed.qml): velocidade ao vivo, gráfico de 60 s e totais ----
            Item {
              width: parent.width
              height: 16
              Text {
                text: "Uso da rede" + (NetSpeed.iface ? " · " + NetSpeed.iface : "")
                color: root.theme.textMuted
                font.pixelSize: 10
                font.family: root.font
              }
              Text {
                anchors.right: parent.right
                text: "<font color='" + root.theme.accentGreen + "'>↓ " + NetSpeed.fmtRate(NetSpeed.down) + "</font>   "
                      + "<font color='" + root.theme.accentPrimary + "'>↑ " + NetSpeed.fmtRate(NetSpeed.up) + "</font>"
                textFormat: Text.RichText
                font.pixelSize: 11
                font.bold: true
                font.family: root.font
              }
            }
            // download (verde) e upload (azul) na mesma escala: 100% = maior valor dos últimos 60 s
            Item {
              id: netGraph
              width: parent.width
              height: 56
              readonly property real peak: Math.max(1024, Math.max.apply(null, NetSpeed.downHist.concat(NetSpeed.upHist, [0])))
              HistoryGraph {
                anchors.fill: parent
                theme: root.theme
                capacity: NetSpeed.histSize
                lineColor: root.theme.accentGreen
                values: NetSpeed.downHist.map(v => v / netGraph.peak * 100)
              }
              HistoryGraph {
                anchors.fill: parent
                theme: root.theme
                color: "transparent"
                border.width: 0
                capacity: NetSpeed.histSize
                lineColor: root.theme.accentPrimary
                values: NetSpeed.upHist.map(v => v / netGraph.peak * 100)
              }
              Text {
                anchors.top: parent.top; anchors.right: parent.right; anchors.margins: 4
                text: "pico " + NetSpeed.fmtRate(netGraph.peak)
                color: root.theme.textMuted
                font.pixelSize: 9
                font.family: root.font
              }
            }
            Item {
              width: parent.width
              height: 16
              Text {
                text: "Total desde o boot"
                color: root.theme.textMuted
                font.pixelSize: 10
                font.family: root.font
              }
              Text {
                anchors.right: parent.right
                text: "↓ " + NetSpeed.fmtBytes(NetSpeed.rxTotal) + "   ↑ " + NetSpeed.fmtBytes(NetSpeed.txTotal)
                color: root.theme.textPrimary
                font.pixelSize: 10
                font.family: root.font
              }
            }

            Rectangle { width: parent.width; height: 1; color: root.theme.bgBorder }

            Text {
              width: parent.width
              text: netPopup.loading ? "Redes Wi-Fi (carregando…)" : "Redes Wi-Fi"
              color: root.theme.textMuted
              font.pixelSize: 10
              font.family: root.font
            }
            Text {
              visible: !netPopup.loading && netPopup.wifi.length === 0
              width: parent.width
              text: "Nenhuma rede Wi-Fi encontrada"
              color: root.theme.textSecondary
              font.pixelSize: 11
              font.family: root.font
            }
            Column {
              width: parent.width
              spacing: 2
              Repeater {
                model: netPopup.wifi
                Item {
                  required property var modelData
                  width: parent.width
                  height: 20
                  Text {
                    id: sigIcon
                    anchors.verticalCenter: parent.verticalCenter
                    text: parent.modelData.signal >= 75 ? "󰤨" : parent.modelData.signal >= 50 ? "󰤥" : parent.modelData.signal >= 25 ? "󰤢" : "󰤟"
                    color: parent.modelData.inUse ? root.theme.accentGreen : root.theme.textSecondary
                    font.pixelSize: 13
                    font.family: root.font
                  }
                  Text {
                    anchors.left: sigIcon.right
                    anchors.leftMargin: 8
                    anchors.right: lockIcon.left
                    anchors.rightMargin: 6
                    anchors.verticalCenter: parent.verticalCenter
                    text: parent.modelData.ssid
                    elide: Text.ElideRight
                    color: parent.modelData.inUse ? root.theme.textPrimary : root.theme.textSecondary
                    font.bold: parent.modelData.inUse
                    font.pixelSize: 11
                    font.family: root.font
                  }
                  Text {
                    id: lockIcon
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text: (parent.modelData.secure ? "󰌾 " : "") + parent.modelData.signal + "%"
                    color: root.theme.textMuted
                    font.pixelSize: 10
                    font.family: root.font
                  }
                }
              }
            }
          }

          // ---- Updates ----
          BarPopup {
            id: updPopup
            theme: root.theme
            anchorItem: updatesPill
            barWindow: barWin
            popupWidth: 340
            open: barWin.openPopup === "updates"
            onCloseRequested: barWin.openPopup = ""

            readonly property var entries: {
              const out = [];
              for (const l of SystemInfo.repoUpdateList) out.push({ line: l, aur: false });
              for (const l of SystemInfo.aurUpdateList) out.push({ line: l, aur: true });
              return out;
            }

            Text {
              width: parent.width
              text: "Atualizações disponíveis: " + SystemInfo.totalUpdates
              color: root.theme.accentPrimary
              font.pixelSize: 12
              font.family: root.font
              font.bold: true
            }
            Text {
              width: parent.width
              text: "pacman: " + SystemInfo.repoUpdates + (SystemInfo.aurHelper ? "   ·   AUR (" + SystemInfo.aurHelper + "): " + SystemInfo.aurUpdates : "")
              color: root.theme.textSecondary
              font.pixelSize: 10
              font.family: root.font
            }
            Text {
              visible: SystemInfo.updatesToolMissing
              width: parent.width
              wrapMode: Text.WordWrap
              text: "checkupdates não encontrado. Instale o pacote pacman-contrib para contar as atualizações do pacman."
              color: root.theme.accentOrange
              font.pixelSize: 10
              font.family: root.font
            }

            ListView {
              id: updList
              width: parent.width
              height: Math.min(contentHeight, 320)
              clip: true
              spacing: 1
              boundsBehavior: Flickable.StopAtBounds
              model: updPopup.entries
              delegate: Item {
                required property var modelData
                width: updList.width
                height: 18
                readonly property var parts: modelData.line.split(/\s+/)
                Text {
                  anchors.left: parent.left
                  anchors.right: verText.left
                  anchors.rightMargin: 8
                  anchors.verticalCenter: parent.verticalCenter
                  text: (parent.modelData.aur ? "󰣇 " : "") + parent.parts[0]
                  elide: Text.ElideRight
                  color: parent.modelData.aur ? root.theme.accentCyan : root.theme.textPrimary
                  font.pixelSize: 10
                  font.family: root.font
                }
                Text {
                  id: verText
                  anchors.right: parent.right
                  anchors.verticalCenter: parent.verticalCenter
                  text: parent.parts.length >= 4 ? parent.parts[3] : (parent.parts[1] || "")
                  color: root.theme.textMuted
                  font.pixelSize: 10
                  font.family: root.font
                }
              }
            }

            Row {
              spacing: 8
              BarButton {
                theme: root.theme
                text: SystemInfo.updatesRunning ? "Verificando…" : "󰑓 Verificar agora"
                onClicked: SystemInfo.refreshUpdates()
              }
              Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "atualize com: sudo pacman -Syu"
                color: root.theme.textMuted
                font.pixelSize: 10
                font.family: root.font
              }
            }
          }

          // ---- CPU ----
          BarPopup {
            id: cpuPopup
            theme: root.theme
            anchorItem: cpuPill
            barWindow: barWin
            popupWidth: 320
            open: barWin.openPopup === "cpu"
            onCloseRequested: barWin.openPopup = ""
            onOpenChanged: SystemInfo.cpuDetailRefs = Math.max(0, SystemInfo.cpuDetailRefs + (open ? 1 : -1))

            Item {
              width: parent.width
              height: 22
              Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 8
                Text {
                  anchors.verticalCenter: parent.verticalCenter
                  text: ""
                  color: root.theme.accentCyan
                  font.pixelSize: 16
                  font.family: Config.iconFont
                }
                Text {
                  anchors.verticalCenter: parent.verticalCenter
                  text: "Processador"
                  color: root.theme.accentCyan
                  font.pixelSize: 12
                  font.family: root.font
                  font.bold: true
                }
              }
              Text {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: SystemInfo.cpuUsage
                color: root.theme.textPrimary
                font.pixelSize: 16
                font.family: root.font
                font.bold: true
              }
            }
            Text {
              width: parent.width
              text: SystemInfo.cpuModel + " · " + SystemInfo.coreCount + " threads"
              color: root.theme.textSecondary
              font.pixelSize: 10
              font.family: root.font
              elide: Text.ElideRight
            }

            HistoryGraph {
              width: parent.width
              theme: root.theme
              lineColor: root.theme.accentCyan
              values: SystemInfo.cpuHistory
              capacity: SystemInfo.historyLength
            }
            Text {
              width: parent.width
              text: "últimos 60 s"
              horizontalAlignment: Text.AlignRight
              color: root.theme.textMuted
              font.pixelSize: 9
              font.family: root.font
              topPadding: -6
            }

            // per-thread bars
            Text {
              text: "Uso por núcleo"
              color: root.theme.textMuted
              font.pixelSize: 10
              font.family: root.font
            }
            Row {
              id: coreRow
              width: parent.width
              spacing: 4
              readonly property int n: Math.max(1, SystemInfo.coreCount)
              Repeater {
                model: coreRow.n
                Column {
                  required property int index
                  readonly property real usage: SystemInfo.coreUsage[index] || 0
                  spacing: 2
                  width: (coreRow.width - (coreRow.n - 1) * coreRow.spacing) / coreRow.n
                  Rectangle {
                    width: parent.width
                    height: 36
                    radius: 3
                    color: root.theme.bgSurface
                    border.width: 1
                    border.color: root.theme.bgBorder
                    clip: true
                    Rectangle {
                      anchors.bottom: parent.bottom
                      width: parent.width
                      height: parent.height * Math.min(100, parent.parent.usage) / 100
                      radius: 3
                      color: parent.parent.usage >= 85 ? root.theme.accentRed : parent.parent.usage >= 60 ? root.theme.accentOrange : root.theme.accentCyan
                      Behavior on height { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
                      Behavior on color { ColorAnimation { duration: 200 } }
                    }
                  }
                  Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: parent.index
                    color: root.theme.textMuted
                    font.pixelSize: 8
                    font.family: root.font
                  }
                }
              }
            }

            Column {
              width: parent.width
              spacing: 2
              InfoRow { theme: root.theme; label: "Frequência"; value: SystemInfo.cpuFreq || "…" }
              InfoRow {
                theme: root.theme; label: "Temperatura"; value: SystemInfo.temperature
                valueColor: parseInt(SystemInfo.temperature) >= 85 ? root.theme.accentRed : parseInt(SystemInfo.temperature) >= 70 ? root.theme.accentOrange : root.theme.textPrimary
              }
              InfoRow { theme: root.theme; label: "Carga (1/5/15 min)"; value: SystemInfo.loadAvg || "…" }
              InfoRow { theme: root.theme; label: "Ligado há"; value: SystemInfo.uptime || "…" }
            }

            Rectangle { width: parent.width; height: 1; color: root.theme.bgBorder }

            Text {
              text: "Processos que mais usam CPU"
              color: root.theme.textMuted
              font.pixelSize: 10
              font.family: root.font
            }
            Column {
              width: parent.width
              spacing: 3
              Repeater {
                model: SystemInfo.topCpu
                Item {
                  required property var modelData
                  width: parent.width
                  height: 18
                  Rectangle {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    height: parent.height
                    radius: 4
                    width: parent.width * Math.min(100, parent.modelData.value) / 100
                    color: Qt.rgba(root.theme.accentCyan.r, root.theme.accentCyan.g, root.theme.accentCyan.b, 0.18)
                    Behavior on width { NumberAnimation { duration: 250 } }
                  }
                  Text {
                    anchors.left: parent.left
                    anchors.leftMargin: 6
                    anchors.right: cpuVal.left
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    text: parent.modelData.name
                    elide: Text.ElideRight
                    color: root.theme.textPrimary
                    font.pixelSize: 10
                    font.family: root.font
                  }
                  Text {
                    id: cpuVal
                    anchors.right: parent.right
                    anchors.rightMargin: 6
                    anchors.verticalCenter: parent.verticalCenter
                    text: parent.modelData.value.toFixed(1) + "%"
                    color: root.theme.textSecondary
                    font.pixelSize: 10
                    font.family: root.font
                  }
                }
              }
            }

            BarButton {
              theme: root.theme
              text: "󰄪 Abrir btop"
              onClicked: { barWin.openPopup = ""; Quickshell.execDetached(Config.btopCommand); }
            }
          }

          // ---- RAM ----
          BarPopup {
            id: ramPopup
            theme: root.theme
            anchorItem: ramPill
            barWindow: barWin
            popupWidth: 320
            open: barWin.openPopup === "ram"
            onCloseRequested: barWin.openPopup = ""
            onOpenChanged: SystemInfo.memDetailRefs = Math.max(0, SystemInfo.memDetailRefs + (open ? 1 : -1))

            Item {
              width: parent.width
              height: 22
              Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 8
                Text {
                  anchors.verticalCenter: parent.verticalCenter
                  text: ""
                  color: root.theme.accentGreen
                  font.pixelSize: 16
                  font.family: Config.iconFont
                }
                Text {
                  anchors.verticalCenter: parent.verticalCenter
                  text: "Memória"
                  color: root.theme.accentGreen
                  font.pixelSize: 12
                  font.family: root.font
                  font.bold: true
                }
              }
              Text {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: SystemInfo.memoryUsage
                color: root.theme.textPrimary
                font.pixelSize: 16
                font.family: root.font
                font.bold: true
              }
            }
            Text {
              width: parent.width
              text: SystemInfo.gib(SystemInfo.memUsedKb) + " de " + SystemInfo.gib(SystemInfo.memTotalKb) + " em uso"
              color: root.theme.textSecondary
              font.pixelSize: 10
              font.family: root.font
            }

            // stacked bar: used | cache | free
            Rectangle {
              id: memBar
              width: parent.width
              height: 10
              radius: 5
              color: root.theme.bgSurface
              border.width: 1
              border.color: root.theme.bgBorder
              clip: true
              readonly property real total: Math.max(1, SystemInfo.memTotalKb)
              Row {
                anchors.fill: parent
                anchors.margins: 1
                Rectangle {
                  height: parent.height
                  width: parent.width * SystemInfo.memUsedKb / memBar.total
                  color: root.theme.accentGreen
                  Behavior on width { NumberAnimation { duration: 250 } }
                }
                Rectangle {
                  height: parent.height
                  width: parent.width * Math.max(0, Math.min(SystemInfo.memCachedKb + SystemInfo.memBuffersKb, SystemInfo.memAvailKb)) / memBar.total
                  color: Qt.rgba(root.theme.accentGreen.r, root.theme.accentGreen.g, root.theme.accentGreen.b, 0.35)
                  Behavior on width { NumberAnimation { duration: 250 } }
                }
              }
            }

            HistoryGraph {
              width: parent.width
              theme: root.theme
              lineColor: root.theme.accentGreen
              values: SystemInfo.memHistory
              capacity: SystemInfo.historyLength
            }
            Text {
              width: parent.width
              text: "últimos 60 s"
              horizontalAlignment: Text.AlignRight
              color: root.theme.textMuted
              font.pixelSize: 9
              font.family: root.font
              topPadding: -6
            }

            Column {
              width: parent.width
              spacing: 2
              InfoRow { theme: root.theme; label: "Em uso"; value: SystemInfo.gib(SystemInfo.memUsedKb); valueColor: root.theme.accentGreen }
              InfoRow { theme: root.theme; label: "Disponível"; value: SystemInfo.gib(SystemInfo.memAvailKb) }
              InfoRow { theme: root.theme; label: "Cache"; value: SystemInfo.gib(SystemInfo.memCachedKb) }
              InfoRow { theme: root.theme; label: "Buffers"; value: SystemInfo.mib(SystemInfo.memBuffersKb) }
              InfoRow {
                theme: root.theme; label: "Swap"
                value: SystemInfo.swapTotalKb > 0 ? SystemInfo.mib(SystemInfo.swapUsedKb) + " / " + SystemInfo.gib(SystemInfo.swapTotalKb) : "desativada"
                valueColor: SystemInfo.swapTotalKb > 0 && SystemInfo.swapUsedKb / SystemInfo.swapTotalKb > 0.5 ? root.theme.accentOrange : root.theme.textPrimary
              }
              InfoRow {
                theme: root.theme; label: "Zswap"
                visible: SystemInfo.zswappedKb > 0 || SystemInfo.zswapKb > 0
                value: SystemInfo.mib(SystemInfo.zswapKb) + " usados · guarda " + SystemInfo.mib(SystemInfo.zswappedKb)
              }
            }

            Rectangle { width: parent.width; height: 1; color: root.theme.bgBorder }

            Text {
              text: "Processos que mais usam memória"
              color: root.theme.textMuted
              font.pixelSize: 10
              font.family: root.font
            }
            Column {
              width: parent.width
              spacing: 3
              Repeater {
                model: SystemInfo.topMem
                Item {
                  required property var modelData
                  width: parent.width
                  height: 18
                  Rectangle {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    height: parent.height
                    radius: 4
                    width: parent.width * Math.min(1, parent.modelData.kb / Math.max(1, SystemInfo.memTotalKb))
                    color: Qt.rgba(root.theme.accentGreen.r, root.theme.accentGreen.g, root.theme.accentGreen.b, 0.18)
                    Behavior on width { NumberAnimation { duration: 250 } }
                  }
                  Text {
                    anchors.left: parent.left
                    anchors.leftMargin: 6
                    anchors.right: memVal.left
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    text: parent.modelData.name
                    elide: Text.ElideRight
                    color: root.theme.textPrimary
                    font.pixelSize: 10
                    font.family: root.font
                  }
                  Text {
                    id: memVal
                    anchors.right: parent.right
                    anchors.rightMargin: 6
                    anchors.verticalCenter: parent.verticalCenter
                    text: SystemInfo.mib(parent.modelData.kb)
                    color: root.theme.textSecondary
                    font.pixelSize: 10
                    font.family: root.font
                  }
                }
              }
            }

            BarButton {
              theme: root.theme
              text: "󰄪 Abrir btop"
              onClicked: { barWin.openPopup = ""; Quickshell.execDetached(Config.btopCommand); }
            }
          }

          // ---- GPU ----
          BarPopup {
            id: gpuPopup
            theme: root.theme
            anchorItem: gpuPill
            barWindow: barWin
            popupWidth: 300
            open: barWin.openPopup === "gpu"
            onCloseRequested: barWin.openPopup = ""
            onOpenChanged: SystemInfo.gpuDetailRefs = Math.max(0, SystemInfo.gpuDetailRefs + (open ? 1 : -1))

            Item {
              width: parent.width
              height: 22
              Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 8
                Text {
                  anchors.verticalCenter: parent.verticalCenter
                  text: "󰢮"
                  color: root.theme.accentPrimary
                  font.pixelSize: 16
                  font.family: Config.iconFont
                }
                Text {
                  anchors.verticalCenter: parent.verticalCenter
                  text: "Placa de vídeo"
                  color: root.theme.accentPrimary
                  font.pixelSize: 12
                  font.family: root.font
                  font.bold: true
                }
              }
              Text {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: SystemInfo.gpuBusy + "%"
                color: root.theme.textPrimary
                font.pixelSize: 16
                font.family: root.font
                font.bold: true
              }
            }
            Text {
              width: parent.width
              text: "AMD Radeon Vega (integrada, Renoir)"
              color: root.theme.textSecondary
              font.pixelSize: 10
              font.family: root.font
            }
            HistoryGraph {
              width: parent.width
              theme: root.theme
              lineColor: root.theme.accentPrimary
              values: SystemInfo.gpuHistory
              capacity: SystemInfo.historyLength
            }
            Text {
              width: parent.width
              text: "últimos 60 s"
              horizontalAlignment: Text.AlignRight
              color: root.theme.textMuted
              font.pixelSize: 9
              font.family: root.font
              topPadding: -6
            }
            Column {
              width: parent.width
              spacing: 2
              InfoRow {
                theme: root.theme; label: "VRAM"
                value: SystemInfo.vramTotal > 0 ? Math.round(SystemInfo.vramUsed / 1048576) + " / " + Math.round(SystemInfo.vramTotal / 1048576) + " MiB" : "…"
                valueColor: SystemInfo.vramTotal > 0 && SystemInfo.vramUsed / SystemInfo.vramTotal > 0.9 ? root.theme.accentOrange : root.theme.textPrimary
              }
              InfoRow {
                theme: root.theme; label: "Memória compartilhada (GTT)"
                value: SystemInfo.gttTotal > 0 ? (SystemInfo.gttUsed / 1073741824).toFixed(2) + " / " + (SystemInfo.gttTotal / 1073741824).toFixed(1) + " GiB" : "…"
              }
              InfoRow { theme: root.theme; label: "Clock"; value: SystemInfo.gpuClock || "…" }
              InfoRow { theme: root.theme; label: "Temperatura"; value: SystemInfo.gpuTemp || "…" }
              InfoRow { theme: root.theme; label: "Consumo (APU)"; value: SystemInfo.gpuPower || "…"; visible: SystemInfo.gpuPower !== "" }
            }
            Text {
              width: parent.width
              wrapMode: Text.WordWrap
              text: "A GPU integrada usa a RAM do sistema: os 512 MiB de VRAM são reservados, o resto vem da memória compartilhada."
              color: root.theme.textMuted
              font.pixelSize: 9
              font.family: root.font
            }
            BarButton {
              theme: root.theme
              text: "󰄪 Abrir btop"
              onClicked: { barWin.openPopup = ""; Quickshell.execDetached(Config.btopCommand); }
            }
          }

          // ---- Layout das janelas (wslayout/) — botão direito no indicador ----
          BarPopup {
            id: wsLayoutPopup
            theme: root.theme
            anchorItem: wsLayoutBtn
            barWindow: barWin
            popupWidth: 300
            open: barWin.openPopup === "wslayout"
            onCloseRequested: barWin.openPopup = ""
            readonly property int ws: WsLayout.wsOfMonitor(barWin.modelData.name)
            readonly property string cur: WsLayout.layoutOfMonitor(barWin.modelData.name)

            Text {
              width: parent.width
              text: "Layout do workspace " + wsLayoutPopup.ws
              color: root.theme.accentPrimary
              font.pixelSize: 12
              font.bold: true
              font.family: root.font
            }
            Repeater {
              model: WsLayout.order
              Rectangle {
                id: wsRow
                required property string modelData
                readonly property bool sel: wsLayoutPopup.cur === modelData
                width: parent.width
                height: 44
                radius: 10
                color: sel ? Qt.tint(root.theme.bgSurface, Qt.rgba(root.theme.accentPrimary.r, root.theme.accentPrimary.g, root.theme.accentPrimary.b, 0.22))
                     : wsArea.containsMouse ? root.theme.bgSurface : "transparent"
                Row {
                  anchors.verticalCenter: parent.verticalCenter
                  anchors.left: parent.left
                  anchors.leftMargin: 10
                  spacing: 12
                  Text {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 22
                    text: WsLayout.iconOf(wsRow.modelData)
                    color: wsRow.sel ? root.theme.accentPrimary : root.theme.textSecondary
                    font.pixelSize: 18
                    font.family: Config.iconFont
                  }
                  Column {
                    anchors.verticalCenter: parent.verticalCenter
                    Text {
                      text: WsLayout.nameOf(wsRow.modelData) + "  ·  " + wsRow.modelData + (wsRow.sel ? "  ✓" : "")
                      color: root.theme.textPrimary
                      font.pixelSize: 11
                      font.bold: wsRow.sel
                      font.family: root.font
                    }
                    Text {
                      text: WsLayout.info[wsRow.modelData] ? WsLayout.info[wsRow.modelData].desc : ""
                      color: root.theme.textMuted
                      font.pixelSize: 9
                      font.family: root.font
                    }
                  }
                }
                MouseArea {
                  id: wsArea
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onClicked: { WsLayout.set(wsRow.modelData, wsLayoutPopup.ws); barWin.openPopup = ""; }
                }
              }
            }
            Text {
              width: parent.width
              wrapMode: Text.WordWrap
              text: "SUPER+TAB próximo · SUPER+SHIFT+TAB anterior · vale só pra este workspace (o hyprctl reload volta ao padrão)"
              color: root.theme.textMuted
              font.pixelSize: 9
              font.family: root.font
            }
          }

          // ---- Notifications ----
          BarPopup {
            id: notifPopup
            theme: root.theme
            anchorItem: notifBtn
            barWindow: barWin
            popupWidth: 380
            open: barWin.openPopup === "notifications"
            onCloseRequested: barWin.openPopup = ""
            onOpenChanged: if (open) NotificationService.markRead()

            // histórico agrupado por app (notifications/NotificationHistory.qml, também usado na central)
            NotificationHistory {
              width: parent.width
              theme: root.theme
              font: root.font
              maxHeight: 460
            }
            Text {
              width: parent.width
              text: "Clique direito no sino liga/desliga o Não perturbe"
              color: root.theme.textMuted
              font.pixelSize: 9
              font.family: root.font
            }
          }

          // ---- Media (MPRIS mini-player) ----
          BarPopup {
            id: mediaPopup
            theme: root.theme
            anchorItem: mediaPill
            barWindow: barWin
            popupWidth: 340
            open: barWin.openPopup === "media"
            onCloseRequested: barWin.openPopup = ""

            readonly property var p: root.activePlayer
            function fmt(sec) {
              if (!(sec >= 0) || !isFinite(sec)) return "0:00";
              sec = Math.floor(sec);
              const h = Math.floor(sec / 3600), m = Math.floor((sec % 3600) / 60), s = sec % 60;
              return (h > 0 ? h + ":" + (m < 10 ? "0" : "") : "") + m + ":" + (s < 10 ? "0" : "") + s;
            }

            // position is not pushed by MPRIS; refresh it only while visible and playing
            Timer {
              interval: 1000
              repeat: true
              running: mediaPopup.open && mediaPopup.p !== null && mediaPopup.p.isPlaying
              triggeredOnStart: true
              onTriggered: if (mediaPopup.p) mediaPopup.p.positionChanged()
            }
            onOpenChanged: if (open && p) p.positionChanged()

            Text {
              visible: mediaPopup.p === null
              text: "Nada tocando"
              color: root.theme.textMuted
              font.pixelSize: 11
              font.family: root.font
            }

            Row {
              visible: mediaPopup.p !== null
              width: parent.width
              spacing: 12

              ClippingRectangle {
                width: 88; height: 88
                radius: 10
                color: root.theme.bgSurface
                border.width: 1
                border.color: root.theme.bgBorder
                Text {
                  anchors.centerIn: parent
                  visible: cover.status !== Image.Ready
                  text: "󰝚"
                  color: root.theme.textMuted
                  font.pixelSize: 32
                  font.family: Config.iconFont
                }
                Image {
                  id: cover
                  anchors.fill: parent
                  source: mediaPopup.p ? (mediaPopup.p.trackArtUrl || "") : ""
                  fillMode: Image.PreserveAspectCrop
                  asynchronous: true
                  cache: true
                  sourceSize.width: 176
                  sourceSize.height: 176
                  opacity: status === Image.Ready ? 1 : 0
                  Behavior on opacity { NumberAnimation { duration: 250 } }
                }
              }

              Column {
                width: parent.width - 100
                spacing: 3
                anchors.verticalCenter: parent.verticalCenter
                Text {
                  width: parent.width
                  text: mediaPopup.p ? (mediaPopup.p.trackTitle || "Sem título") : ""
                  wrapMode: Text.WordWrap
                  maximumLineCount: 2
                  elide: Text.ElideRight
                  color: root.theme.textPrimary
                  font.pixelSize: 12
                  font.bold: true
                  font.family: root.font
                }
                Text {
                  width: parent.width
                  visible: text !== ""
                  text: mediaPopup.p ? (mediaPopup.p.trackArtist || "") : ""
                  elide: Text.ElideRight
                  color: root.theme.accentPrimary
                  font.pixelSize: 11
                  font.family: root.font
                }
                Text {
                  width: parent.width
                  visible: text !== ""
                  text: mediaPopup.p ? (mediaPopup.p.trackAlbum || "") : ""
                  elide: Text.ElideRight
                  color: root.theme.textSecondary
                  font.pixelSize: 10
                  font.family: root.font
                }
                Text {
                  width: parent.width
                  text: mediaPopup.p ? (mediaPopup.p.identity || "") : ""
                  elide: Text.ElideRight
                  color: root.theme.textMuted
                  font.pixelSize: 9
                  font.family: root.font
                }
              }
            }

            // progress + seek
            Column {
              visible: mediaPopup.p !== null && mediaPopup.p.lengthSupported && mediaPopup.p.length > 0
              width: parent.width
              spacing: 3
              Item {
                id: seekBar
                width: parent.width
                height: 14
                readonly property real frac: mediaPopup.p && mediaPopup.p.length > 0 ? Math.max(0, Math.min(1, mediaPopup.p.position / mediaPopup.p.length)) : 0
                readonly property bool canSeek: mediaPopup.p !== null && mediaPopup.p.canSeek
                Rectangle {
                  anchors.verticalCenter: parent.verticalCenter
                  width: parent.width; height: 4; radius: 2
                  color: root.theme.bgSurface
                }
                Rectangle {
                  anchors.verticalCenter: parent.verticalCenter
                  width: parent.width * seekBar.frac; height: 4; radius: 2
                  color: root.theme.accentPrimary
                  Behavior on width { enabled: !seekMouse.pressed; NumberAnimation { duration: 900 } }
                }
                Rectangle {
                  visible: seekBar.canSeek && (seekMouse.containsMouse || seekMouse.pressed)
                  x: parent.width * seekBar.frac - width / 2
                  anchors.verticalCenter: parent.verticalCenter
                  width: 12; height: 12; radius: 6
                  color: root.theme.textPrimary
                }
                MouseArea {
                  id: seekMouse
                  anchors.fill: parent
                  enabled: seekBar.canSeek
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onClicked: (mouse) => {
                    const p = mediaPopup.p;
                    if (!p) return;
                    p.position = Math.max(0, Math.min(1, mouse.x / width)) * p.length;
                  }
                }
              }
              Item {
                width: parent.width
                height: 12
                Text {
                  text: mediaPopup.fmt(mediaPopup.p ? mediaPopup.p.position : 0)
                  color: root.theme.textMuted
                  font.pixelSize: 9
                  font.family: root.font
                }
                Text {
                  anchors.right: parent.right
                  text: mediaPopup.fmt(mediaPopup.p ? mediaPopup.p.length : 0)
                  color: root.theme.textMuted
                  font.pixelSize: 9
                  font.family: root.font
                }
              }
            }

            // controls
            Item {
              visible: mediaPopup.p !== null
              width: parent.width
              height: 36
              Row {
                anchors.centerIn: parent
                spacing: 10
                QuickButton {
                  anchors.verticalCenter: parent.verticalCenter
                  theme: root.theme
                  visible: mediaPopup.p !== null && mediaPopup.p.shuffleSupported
                  icon: "󰒝"
                  active: mediaPopup.p !== null && mediaPopup.p.shuffle
                  iconColor: active ? root.theme.accentPrimary : root.theme.textSecondary
                  onClicked: mediaPopup.p.shuffle = !mediaPopup.p.shuffle
                }
                QuickButton {
                  anchors.verticalCenter: parent.verticalCenter
                  theme: root.theme
                  icon: "󰒮"
                  iconColor: mediaPopup.p && mediaPopup.p.canGoPrevious ? root.theme.textPrimary : root.theme.textMuted
                  onClicked: if (mediaPopup.p && mediaPopup.p.canGoPrevious) mediaPopup.p.previous()
                }
                Rectangle {
                  anchors.verticalCenter: parent.verticalCenter
                  width: 36; height: 36; radius: 18
                  color: playMouse.containsMouse ? Qt.lighter(root.theme.accentPrimary, 1.15) : root.theme.accentPrimary
                  Behavior on color { ColorAnimation { duration: 120 } }
                  Text {
                    anchors.centerIn: parent
                    text: mediaPopup.p && mediaPopup.p.isPlaying ? "󰏤" : "󰐊"
                    color: root.theme.bgBase
                    font.pixelSize: 18
                    font.family: Config.iconFont
                  }
                  MouseArea {
                    id: playMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: if (mediaPopup.p) mediaPopup.p.togglePlaying()
                  }
                }
                QuickButton {
                  anchors.verticalCenter: parent.verticalCenter
                  theme: root.theme
                  icon: "󰒭"
                  iconColor: mediaPopup.p && mediaPopup.p.canGoNext ? root.theme.textPrimary : root.theme.textMuted
                  onClicked: if (mediaPopup.p && mediaPopup.p.canGoNext) mediaPopup.p.next()
                }
                QuickButton {
                  anchors.verticalCenter: parent.verticalCenter
                  theme: root.theme
                  visible: mediaPopup.p !== null && mediaPopup.p.loopSupported
                  readonly property int ls: mediaPopup.p ? mediaPopup.p.loopState : 0
                  icon: ls === MprisLoopState.Track ? "󰑘" : ls === MprisLoopState.Playlist ? "󰑖" : "󰑗"
                  active: ls !== MprisLoopState.None
                  iconColor: active ? root.theme.accentPrimary : root.theme.textSecondary
                  onClicked: {
                    const p = mediaPopup.p;
                    if (!p) return;
                    p.loopState = p.loopState === MprisLoopState.None ? MprisLoopState.Playlist
                                : p.loopState === MprisLoopState.Playlist ? MprisLoopState.Track
                                : MprisLoopState.None;
                  }
                }
              }
            }

            // player volume
            Item {
              visible: mediaPopup.p !== null && mediaPopup.p.volumeSupported
              width: parent.width
              height: 18
              Text {
                id: pvIcon
                anchors.verticalCenter: parent.verticalCenter
                text: "󰕾"
                color: root.theme.textSecondary
                font.pixelSize: 13
                font.family: Config.iconFont
              }
              Item {
                id: pvSlider
                anchors.left: pvIcon.right
                anchors.leftMargin: 10
                anchors.right: pvPct.left
                anchors.rightMargin: 10
                anchors.verticalCenter: parent.verticalCenter
                height: 14
                readonly property real v: mediaPopup.p ? Math.max(0, Math.min(1, mediaPopup.p.volume)) : 0
                Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 4; radius: 2; color: root.theme.bgSurface }
                Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width * pvSlider.v; height: 4; radius: 2; color: root.theme.accentPrimary }
                MouseArea {
                  anchors.fill: parent
                  cursorShape: Qt.PointingHandCursor
                  function setFrom(x) { if (mediaPopup.p) mediaPopup.p.volume = Math.max(0, Math.min(1, x / width)); }
                  onPressed: (mouse) => setFrom(mouse.x)
                  onPositionChanged: (mouse) => { if (pressed) setFrom(mouse.x); }
                }
              }
              Text {
                id: pvPct
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: Math.round(pvSlider.v * 100) + "%"
                color: root.theme.textMuted
                font.pixelSize: 9
                font.family: root.font
              }
            }

            // choose player when more than one
            Flow {
              visible: Mpris.players.values.length > 1
              width: parent.width
              spacing: 4
              Repeater {
                model: Mpris.players.values
                BarButton {
                  required property var modelData
                  theme: root.theme
                  text: modelData.identity || "Player"
                  highlighted: root.activePlayer === modelData
                  onClicked: root.manualPlayer = modelData
                }
              }
            }
          }

          // ---- Pomodoro ----
          BarPopup {
            id: pomoPopup
            theme: root.theme
            anchorItem: pomoBtn
            barWindow: barWin
            popupWidth: 260
            open: barWin.openPopup === "pomodoro"
            onCloseRequested: barWin.openPopup = ""
            readonly property color modeColor: Pomodoro.mode === "focus" ? root.theme.accentOrange
              : (Pomodoro.mode === "short" || Pomodoro.mode === "long") ? root.theme.accentGreen : root.theme.accentPrimary

            Text {
              width: parent.width
              text: "󰔛  Pomodoro"
              color: root.theme.accentPrimary
              font.pixelSize: 12
              font.family: root.font
              font.bold: true
            }
            Text {
              width: parent.width
              horizontalAlignment: Text.AlignHCenter
              text: Pomodoro.timeString
              color: root.theme.textPrimary
              font.pixelSize: 34
              font.bold: true
              font.family: root.font
            }
            Text {
              width: parent.width
              horizontalAlignment: Text.AlignHCenter
              text: Pomodoro.modeLabel + (Pomodoro.running ? "" : (Pomodoro.mode === "idle" ? "" : " · pausado"))
              color: pomoPopup.modeColor
              font.pixelSize: 11
              font.family: root.font
              topPadding: -6
            }
            Rectangle {
              width: parent.width
              height: 6
              radius: 3
              color: root.theme.bgSurface
              Rectangle {
                width: parent.width * Pomodoro.progress
                height: parent.height
                radius: 3
                color: pomoPopup.modeColor
                Behavior on width { NumberAnimation { duration: 900 } }
              }
            }
            // cycle dots (4 focus sessions until the long break)
            Row {
              anchors.horizontalCenter: parent.horizontalCenter
              spacing: 6
              Repeater {
                model: Pomodoro.longEvery
                Rectangle {
                  required property int index
                  width: 10; height: 10; radius: 5
                  color: index < Pomodoro.cycle ? root.theme.accentOrange : "transparent"
                  border.width: 1
                  border.color: index < Pomodoro.cycle ? root.theme.accentOrange : root.theme.textMuted
                }
              }
            }
            Row {
              anchors.horizontalCenter: parent.horizontalCenter
              spacing: 6
              BarButton {
                theme: root.theme
                highlighted: true
                text: Pomodoro.running ? "󰏤 Pausar" : "󰐊 " + (Pomodoro.mode === "idle" ? "Iniciar" : "Continuar")
                onClicked: Pomodoro.toggle()
              }
              BarButton {
                theme: root.theme
                text: "󰒭 Pular"
                visible: Pomodoro.mode !== "idle"
                onClicked: Pomodoro.skip()
              }
              BarButton {
                theme: root.theme
                text: "󰑐 Zerar"
                onClicked: Pomodoro.reset()
              }
            }
            Rectangle { width: parent.width; height: 1; color: root.theme.bgBorder }
            InfoRow { theme: root.theme; label: "Sessões de foco hoje"; value: Pomodoro.todayCount + " (" + Math.round(Pomodoro.todayCount * Pomodoro.focusMin / 6) / 10 + " h)" }
            Text {
              width: parent.width
              wrapMode: Text.WordWrap
              text: Pomodoro.focusMin + " min de foco, " + Pomodoro.shortMin + " de pausa, " + Pomodoro.longMin + " de pausa longa a cada " + Pomodoro.longEvery + ". Na barra: clique inicia/pausa, botão do meio zera."
              color: root.theme.textMuted
              font.pixelSize: 9
              font.family: root.font
            }
          }

          // ---- Weather ----
          BarPopup {
            id: weatherPopup
            theme: root.theme
            anchorItem: weatherPill
            barWindow: barWin
            popupWidth: 380
            open: barWin.openPopup === "weather"
            onCloseRequested: barWin.openPopup = ""

            WeatherPanel {
              width: parent.width
              theme: root.theme
              font: root.font
            }
          }

          // ---- Bar settings ----
          BarPopup {
            id: settingsPopup
            theme: root.theme
            anchorItem: settingsBtn
            barWindow: barWin
            popupWidth: 400
            open: barWin.openPopup === "settings"
            onCloseRequested: barWin.openPopup = ""

            SettingsPanel {
              width: parent.width
              theme: root.theme
              font: root.font
            }
          }
        }
      }
      }
    }
  }
}
