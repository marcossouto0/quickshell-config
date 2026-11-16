import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Widgets
import QtQuick
import "../bar"

// Visão geral dos workspaces (substitui o snappy-switcher no Alt+Tab).
// Em cada monitor mostra os 5 workspaces dele (split-monitor-workspaces:
// 1-5 no 1º monitor, 6-10 no 2º) com miniaturas ao vivo das janelas
// (ScreencopyView; sem captura, mostra ícone + título).
//
//  - Clique numa janela: foca ela.  Clique num workspace: vai pra ele.
//  - Arraste uma janela pra outro workspace: move (sem seguir).
//  - Alt+Tab: abre com a janela anterior (ordem de uso) selecionada; Tab de novo
//    (com Alt segurado) avança, Shift avança pra trás; soltar o Alt foca a
//    seleção. Setas/Tab/Enter também funcionam. Esc fecha.
//
// IPC: quickshell ipc call overview toggle | open | close | altTab | altTabPrev | commit
// Teclado: foco exclusivo SÓ enquanto aberto (no monitor focado).
// Nada roda enquanto está fechado (o conteúdo fica num Loader).
// Depende de: hyprctl (clients -j / dispatch em Lua), bar/BarSettings.qml.
// Usado em: shell.qml.
Scope {
  id: root
  property var theme: DefaultTheme {}
  property string font: "JetBrains Mono Nerd Font"

  readonly property int wsPerMonitor: 5
  property bool open: false
  property bool altMode: false        // aberto pelo Alt+Tab: soltar Alt confirma
  property var clients: []            // saída de `hyprctl clients -j`
  property var order: []              // endereços em ordem de uso (monitor focado)
  property int sel: 0
  property string pendingAction: ""   // "altTab" | "altTabPrev" | "open" enquanto carrega
  readonly property string selAddress: order.length > 0 ? order[Math.max(0, Math.min(sel, order.length - 1))] : ""

  // ---------- comandos do Hyprland (config em Lua: dispatch espera Lua) ----------
  function dispatch(lua) { Quickshell.execDetached(["hyprctl", "dispatch", lua]); }
  function focusWindow(addr) { dispatch('hl.dsp.focus({ window = "address:' + addr + '" })'); }
  function focusWorkspace(id) { dispatch('hl.dsp.focus({ workspace = "' + id + '" })'); }
  function moveWindow(addr, id) {
    dispatch('hl.dsp.window.move({ workspace = "' + id + '", follow = false, window = "address:' + addr + '" })');
    refreshTimer.restart();
  }

  function focusedMonitorId() { return Hyprland.focusedMonitor ? Hyprland.focusedMonitor.id : -1; }
  function wsBaseFor(mon) {
    const ws = mon && mon.activeWorkspace ? mon.activeWorkspace.id : 1;
    return Math.floor((Math.max(1, ws) - 1) / wsPerMonitor) * wsPerMonitor;
  }
  function buildOrder() {
    const mid = focusedMonitorId();
    const list = clients.filter(c => c.monitor === mid && c.workspace && c.workspace.id > 0 && c.mapped !== false);
    list.sort((a, b) => a.focusHistoryID - b.focusHistoryID);
    order = list.map(c => c.address);
  }
  function step(d) {
    if (order.length === 0) return;
    sel = (sel + d + order.length) % order.length;
  }

  function show(action) {
    pendingAction = action;
    clientsProc.running = true;
  }
  function close() { open = false; altMode = false; }
  function commit() {
    const a = selAddress;
    close();
    if (a) focusWindow(a);
  }

  IpcHandler {
    target: "overview"
    function toggle(): void { if (root.open) root.close(); else root.show("open"); }
    function open(): void { if (!root.open) root.show("open"); }
    function close(): void { root.close(); }
    // Alt+Tab: abre (ou avança a seleção se já estiver aberto)
    function altTab(): void { if (root.open) { root.altMode = true; root.step(1); } else root.show("altTab"); }
    function altTabPrev(): void { if (root.open) { root.altMode = true; root.step(-1); } else root.show("altTabPrev"); }
    function commit(): void { if (root.open) root.commit(); }
  }

  Process {
    id: clientsProc
    command: ["hyprctl", "clients", "-j"]
    stdout: StdioCollector {
      onStreamFinished: {
        try { root.clients = JSON.parse(text); } catch (e) { root.clients = []; }
        const act = root.pendingAction;
        root.pendingAction = "";
        if (act === "") return;              // refresh após mover janela
        root.buildOrder();
        if (act === "altTab") { root.altMode = true; root.sel = root.order.length > 1 ? 1 : 0; }
        else if (act === "altTabPrev") { root.altMode = true; root.sel = Math.max(0, root.order.length - 1); }
        else { root.altMode = false; root.sel = 0; }
        root.open = true;
      }
    }
  }
  // depois de mover janelas, relê a lista
  Timer { id: refreshTimer; interval: 150; onTriggered: clientsProc.running = true }

  Variants {
    model: Quickshell.screens

    PanelWindow {
      id: win
      required property var modelData
      screen: modelData
      readonly property var hmon: Hyprland.monitorFor(modelData)
      readonly property bool isFocused: hmon !== null && root.focusedMonitorId() === hmon.id
      visible: root.open
      color: "transparent"
      exclusionMode: ExclusionMode.Ignore
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.namespace: "quickshell-overview"
      WlrLayershell.keyboardFocus: root.open && isFocused ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
      anchors { top: true; bottom: true; left: true; right: true }

      Loader {
        anchors.fill: parent
        active: root.open
        sourceComponent: OverviewScreen {
          ov: root
          theme: root.theme
          font: root.font
          screenData: win.modelData
          hmon: win.hmon
          isFocused: win.isFocused
        }
      }
    }
  }
}
