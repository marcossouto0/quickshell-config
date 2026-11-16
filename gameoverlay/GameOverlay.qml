// [cabeçalho] GameOverlay.qml — Overlay pra jogos (pasta gameoverlay/ é só dele).
// Caixinha transparente num canto do monitor focado com CPU (uso + temp), GPU (uso + temp), RAM e hora.
// Não pega clique nem teclado (mask vazia). SUPER+G ou `quickshell ipc call gameoverlay toggle`;
// opção de aparecer sozinho com o modo jogo. Lê os dados do bar/SystemInfo (que já roda pra barra);
// só a temperatura da GPU e o relógio são lidos a mais, e só enquanto está visível.
// FPS: use o MangoHud dentro do jogo (ver README). Remover: README "Overlay pra jogos".

import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick
import "../bar"

Scope {
  id: root
  property var theme: DefaultTheme {}
  property string font: Config.font
  property bool shown: false
  readonly property bool active: BarSettings.gameOverlayEnabled && shown
  readonly property string corner: BarSettings.gameOverlayCorner   // top-left | top-right | bottom-left | bottom-right

  // aparece/some junto com o modo jogo (se a opção estiver ligada)
  Connections {
    target: GameMode
    function onEnabledChanged() { if (BarSettings.gameOverlayAuto) root.shown = GameMode.enabled; }
  }

  // temperatura da GPU só é lida com alguém pedindo (gpuDetailRefs)
  onActiveChanged: SystemInfo.gpuDetailRefs += active ? 1 : -1

  IpcHandler {
    target: "gameoverlay"
    function toggle(): void { root.shown = !root.shown; }
    function open(): void { root.shown = true; }
    function close(): void { root.shown = false; }
  }

  // janela criada só quando precisa (e destruída 2s depois de fechar) — libera RAM/GPU
  LazyHold { id: winHold; when: root.active; delay: 2000 }
  LazyLoader {
    active: winHold.active
  PanelWindow {
    id: win
    visible: root.active
    screen: Quickshell.screens.find(s => Hyprland.focusedMonitor && s.name === Hyprland.focusedMonitor.name) || Quickshell.screens[0]
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-gameoverlay"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: Region {}     // clique passa direto pro jogo
    readonly property bool top: root.corner.indexOf("top") === 0
    readonly property bool left: root.corner.indexOf("left") > 0
    anchors { top: win.top; bottom: !win.top; left: win.left; right: !win.left }
    margins {
      // não fica por cima da barra
      top: win.top ? 12 + (BarSettings.atBottom ? 0 : BarSettings.windowHeight) : 0
      bottom: win.top ? 0 : 12 + (BarSettings.atBottom ? BarSettings.windowHeight : 0)
      left: win.left ? 12 : 0
      right: win.left ? 0 : 12
    }
    implicitWidth: box.width
    implicitHeight: box.height

    Rectangle {
      id: box
      width: grid.implicitWidth + 20
      height: grid.implicitHeight + 14
      radius: 10
      color: Qt.rgba(0, 0, 0, 0.45)
      border.width: 1
      border.color: Qt.rgba(1, 1, 1, 0.08)

      Grid {
        id: grid
        anchors.centerIn: parent
        columns: 2
        columnSpacing: 10
        rowSpacing: 2
        readonly property var rows: [
          { k: "CPU", v: SystemInfo.cpuUsage + (SystemInfo.temperature !== "N/A" ? "  " + SystemInfo.temperature : ""), c: root.theme.accentPrimary },
          { k: "GPU", v: SystemInfo.gpuAvailable ? Math.round(SystemInfo.gpuBusy) + "%" + (SystemInfo.gpuTemp ? "  " + SystemInfo.gpuTemp : "") : "—", c: root.theme.accentGreen },
          { k: "RAM", v: SystemInfo.memoryUsage, c: root.theme.accentOrange },
          { k: "", v: clock.now, c: root.theme.textPrimary }
        ]
        Repeater {
          model: grid.rows.length * 2
          Text {
            required property int index
            readonly property var r: grid.rows[Math.floor(index / 2)]
            text: index % 2 === 0 ? r.k : r.v
            color: index % 2 === 0 ? r.c : "#ffffff"
            font.pixelSize: 12
            font.bold: index % 2 === 0
            font.family: root.font
            style: Text.Outline
            styleColor: Qt.rgba(0, 0, 0, 0.6)
          }
        }
      }
    }
  }
  }

  QtObject {
    id: clock
    property string now: ""
  }
  Timer {
    interval: 1000
    repeat: true
    running: root.active
    triggeredOnStart: true
    onTriggered: clock.now = Qt.formatTime(new Date(), BarSettings.clock24h ? "HH:mm" : "h:mm AP")
  }
}
