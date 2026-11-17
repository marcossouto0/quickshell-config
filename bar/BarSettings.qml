pragma Singleton

// [cabeçalho] BarSettings.qml — Preferências da barra editadas pelo menu ⚙ (salvas em ~/.local/state/quickshell/bar-settings.json).
// Para adicionar uma opção: crie a `property` no JsonAdapter, um `property alias` e o valor em `defaults`.
// Usado em: quase todos os arquivos de bar/, osd/LayoutOSD.qml e overview/.

import Quickshell
import Quickshell.Io
import QtQuick

// Bar preferences, edited from the settings popup (gear button, right-click on
// an empty bar area, or `quickshell ipc call bar settings`). Persisted as JSON in
// ~/.local/state/quickshell/bar-settings.json and applied live.
Singleton {
  id: root

  property alias showWorkspaces: adapter.showWorkspaces
  property alias showClock: adapter.showClock
  property alias showMedia: adapter.showMedia
  property alias showTitle: adapter.showTitle
  property alias showWeather: adapter.showWeather
  // Bateria (pasta battery/): pílula só aparece se houver bateria; aviso de bateria baixa
  property alias showBattery: adapter.showBattery
  property alias batteryWarn: adapter.batteryWarn
  // Seletor de papel de parede (pasta wallpicker/)
  property alias wallpickerEnabled: adapter.wallpickerEnabled
  property alias wallpaperDir: adapter.wallpaperDir
  property alias wallpaperTarget: adapter.wallpaperTarget     // nome do monitor (ex. "HDMI-A-1") | "both"
  property alias wallpaperFollowTheme: adapter.wallpaperFollowTheme
  property alias showUpdates: adapter.showUpdates
  property alias showVolume: adapter.showVolume
  property alias showCpu: adapter.showCpu
  property alias showRam: adapter.showRam
  property alias showGpu: adapter.showGpu
  property alias showDisk: adapter.showDisk
  // Histórico da área de transferência (pasta clipboard/)
  property alias clipboardEnabled: adapter.clipboardEnabled
  property alias clipboardAutoPaste: adapter.clipboardAutoPaste   // Enter cola no app (senão só copia)
  property alias showNetwork: adapter.showNetwork
  // o que a pílula de rede mostra (só o ícone => ele vai pro grupo de botões rápidos)
  property alias netShowIcon: adapter.netShowIcon
  property alias netShowName: adapter.netShowName
  property alias netShowIp: adapter.netShowIp
  property alias netShowDown: adapter.netShowDown
  property alias netShowUp: adapter.netShowUp
  property alias netUnitFull: adapter.netUnitFull
  readonly property bool netIconOnly: !netShowName && !netShowIp && !netShowDown && !netShowUp
  property alias showTemp: adapter.showTemp
  property alias showMic: adapter.showMic
  property alias showPomodoro: adapter.showPomodoro
  property alias showGameMode: adapter.showGameMode
  // Overlay pra jogos (pasta gameoverlay/)
  property alias gameOverlayEnabled: adapter.gameOverlayEnabled
  property alias gameOverlayAuto: adapter.gameOverlayAuto       // aparece sozinho com o modo jogo
  property alias gameOverlayCorner: adapter.gameOverlayCorner   // top-left | top-right | bottom-left | bottom-right
  property alias showNotifications: adapter.showNotifications
  property alias showTray: adapter.showTray
  property alias showLayout: adapter.showLayout
  property alias layoutOsd: adapter.layoutOsd
  // Layout das janelas (pasta wslayout/): indicador na barra, nome curto, OSD ao trocar e ao mudar de workspace
  property alias showWsLayout: adapter.showWsLayout
  property alias wsLayoutName: adapter.wsLayoutName
  property alias wsLayoutOsd: adapter.wsLayoutOsd
  property alias wsLayoutOsdOnWorkspace: adapter.wsLayoutOsdOnWorkspace
  property alias overviewLive: adapter.overviewLive
  // Lançador de apps (pasta launcher/)
  property alias launcherEnabled: adapter.launcherEnabled
  property alias launcherWindows: adapter.launcherWindows         // prefixo ":" lista janelas abertas
  property alias launcherAllDesktops: adapter.launcherAllDesktops // mostra também apps "só do KDE/GNOME" (OnlyShowIn)
  // notificações (aba "Notificações" do menu ⚙)
  property alias notifPosition: adapter.notifPosition     // top-right | top-center | top-left | bottom-right | bottom-left
  property alias notifTimeout: adapter.notifTimeout       // segundos (quando o app não define)
  property alias notifMaxVisible: adapter.notifMaxVisible // quantas na tela; o resto vira "+N"
  property alias notifAllMonitors: adapter.notifAllMonitors // false = só no monitor focado
  property alias notifSound: adapter.notifSound
  property alias controlCenter: adapter.controlCenter     // só o ícone da central na barra (SUPER+N/IPC sempre abrem)
  property alias ccHideCovered: adapter.ccHideCovered     // esconder da barra o que já está na central
  // Dock (pasta dock/): liga/desliga, nos dois monitores, modo de ocultar e tamanho dos ícones
  property alias dockEnabled: adapter.dockEnabled
  property alias dockBothMonitors: adapter.dockBothMonitors
  property alias dockMode: adapter.dockMode               // "always" | "auto" | "hidden"
  property alias dockIconSize: adapter.dockIconSize
  property alias position: adapter.position
  property alias floating: adapter.floating
  property alias opacity: adapter.opacity
  property alias barHeight: adapter.barHeight
  property alias rounding: adapter.rounding
  property alias floatEdgeGap: adapter.floatEdgeGap   // flutuante: distância da borda da tela (topo ou base)
  property alias floatSideGap: adapter.floatSideGap   // flutuante: distância das laterais
  property alias fontScale: adapter.fontScale
  property alias clock24h: adapter.clock24h
  property alias clockSeconds: adapter.clockSeconds
  property alias dateFormat: adapter.dateFormat
  property alias pomoFocus: adapter.pomoFocus
  property alias pomoShort: adapter.pomoShort
  property alias pomoLong: adapter.pomoLong
  property alias pomoLongEvery: adapter.pomoLongEvery

  // derived sizes
  readonly property int pillHeight: Math.round(24 * fontScale)
  readonly property int innerHeight: Math.max(barHeight, pillHeight + 6)
  // os popups usam a altura da janela da barra (windowHeight), então acompanham esses gaps
  readonly property int edgeGap: floating ? floatEdgeGap : 0
  readonly property int sideGap: floating ? floatSideGap : 0
  readonly property int windowHeight: innerHeight + edgeGap
  readonly property int radius: floating ? rounding : 0
  readonly property bool atBottom: position === "bottom"
  // true = volume, rede, microfone e modo jogo saem da barra (ficam só na central)
  // (independente do ícone da central: a central sempre abre com SUPER+N / IPC)
  readonly property bool ccHides: ccHideCovered
  function px(n) { return Math.round(n * fontScale); }

  readonly property var defaults: ({
    showWorkspaces: true,
    showClock: true,
    showMedia: true,
    showTitle: true,
    showWeather: true,
    showBattery: true,
    batteryWarn: true,
    wallpickerEnabled: true,
    wallpaperDir: "~/Imagens/Wallpapers",
    wallpaperTarget: "both",
    wallpaperFollowTheme: false,
    showUpdates: true,
    showVolume: true,
    showCpu: true,
    showRam: true,
    showGpu: true,
    showDisk: true,
    clipboardEnabled: true,
    clipboardAutoPaste: true,
    showNetwork: true,
    netShowIcon: true,
    netShowName: false,
    netShowIp: false,
    netShowDown: true,
    netShowUp: true,
    netUnitFull: true,
    showTemp: true,
    showMic: true,
    showPomodoro: true,
    showGameMode: true,
    gameOverlayEnabled: true,
    gameOverlayAuto: true,
    gameOverlayCorner: "top-right",
    showNotifications: true,
    showTray: true,
    showLayout: true,
    layoutOsd: true,
    showWsLayout: true,
    wsLayoutName: false,
    wsLayoutOsd: true,
    wsLayoutOsdOnWorkspace: false,
    overviewLive: true,
    launcherEnabled: true,
    launcherWindows: true,
    launcherAllDesktops: false,
    controlCenter: true,
    notifPosition: "top-right",
    notifTimeout: 5,
    notifMaxVisible: 4,
    notifAllMonitors: true,
    notifSound: false,
    ccHideCovered: false,
    dockEnabled: true,
    dockBothMonitors: false,
    dockMode: "auto",
    dockIconSize: 36,
    position: "top",
    floating: true,
    opacity: 0.85,
    barHeight: 34,
    rounding: 14,
    floatEdgeGap: 6,
    floatSideGap: 8,
    fontScale: 1.0,
    clock24h: true,
    clockSeconds: false,
    dateFormat: "short",
    pomoFocus: 25,
    pomoShort: 5,
    pomoLong: 15,
    pomoLongEvery: 4
  })

  function reset() {
    for (const k in defaults) adapter[k] = defaults[k];
  }

  // coalesce bursts of changes (sliders, reset) into one write
  Timer {
    id: saveTimer
    interval: 400
    onTriggered: file.writeAdapter()
  }

  FileView {
    id: file
    path: Quickshell.env("HOME") + "/.local/state/quickshell/bar-settings.json"
    blockLoading: true
    printErrors: false
    // editing the JSON by hand also applies live
    watchChanges: true
    onFileChanged: reload()
    onAdapterUpdated: saveTimer.restart()
    onLoadFailed: (err) => { if (err === FileViewError.FileNotFound) saveTimer.restart(); }

    JsonAdapter {
      id: adapter
      property bool showWorkspaces: true
      property bool showClock: true
      property bool showMedia: true
      property bool showTitle: true
      property bool showWeather: true
      property bool showBattery: true
      property bool batteryWarn: true
      property bool wallpickerEnabled: true
      property string wallpaperDir: "~/Imagens/Wallpapers"
      property string wallpaperTarget: "both"
      property bool wallpaperFollowTheme: false
      property bool showUpdates: true
      property bool showVolume: true
      property bool showCpu: true
      property bool showRam: true
      property bool showGpu: true
      property bool showDisk: true
      property bool clipboardEnabled: true
      property bool clipboardAutoPaste: true
      property bool showNetwork: true
      property bool netShowIcon: true       // pílula de rede: ícone
      property bool netShowName: false      // nome da rede (SSID) ou da interface
      property bool netShowIp: false        // IPv4
      property bool netShowDown: true       // ↓ download
      property bool netShowUp: true         // ↑ upload
      property bool netUnitFull: true       // "1.2 MB/s" (true) ou "1.2M" (false)
      property bool showTemp: true
      property bool showMic: true
      property bool showPomodoro: true
      property bool showGameMode: true
      property bool gameOverlayEnabled: true
      property bool gameOverlayAuto: true
      property string gameOverlayCorner: "top-right"
      property bool showNotifications: true
      property bool showTray: true
      property bool showLayout: true
      property bool layoutOsd: true
      property bool showWsLayout: true
      property bool wsLayoutName: false
      property bool wsLayoutOsd: true
      property bool wsLayoutOsdOnWorkspace: false
      property bool overviewLive: true
      property bool launcherEnabled: true
      property bool launcherWindows: true
      property bool launcherAllDesktops: false
      property bool controlCenter: true
      property string notifPosition: "top-right"
      property int notifTimeout: 5
      property int notifMaxVisible: 4
      property bool notifAllMonitors: true
      property bool notifSound: false
      property bool ccHideCovered: false
      property bool dockEnabled: true
      property bool dockBothMonitors: false
      property string dockMode: "auto"
      property int dockIconSize: 36
      property string position: "top"
      property bool floating: true
      property real opacity: 0.85
      property int barHeight: 34
      property int rounding: 14
      property int floatEdgeGap: 6
      property int floatSideGap: 8
      property real fontScale: 1.0
      property bool clock24h: true
      property bool clockSeconds: false
      property string dateFormat: "short"
      property int pomoFocus: 25
      property int pomoShort: 5
      property int pomoLong: 15
      property int pomoLongEvery: 4
    }
  }
}
