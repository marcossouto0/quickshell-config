pragma Singleton

// [cabeçalho] DockState.qml — Dados da dock: apps fixados (~/.local/state/quickshell/dock.json),
// janelas abertas (`hyprctl clients -j`, relido nos eventos do Hyprland) e as ações
// (abrir, focar/alternar janelas, nova janela, fechar, fixar/soltar).
// Usado em: dock/Dock.qml. Pra remover a dock inteira veja o README (seção "Dock").

import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import QtQuick
import "../bar"

Singleton {
  id: root

  // monitor "principal" (quando a dock não está nos dois): Config.dockMonitor ou, se vazio,
  // o mais à esquerda (menor x, depois menor y). Sem nome fixo → funciona em qualquer máquina.
  readonly property string primaryMonitor: {
    if (Config.dockMonitor !== "" && Quickshell.screens.some(s => s.name === Config.dockMonitor)) return Config.dockMonitor;
    const sc = Quickshell.screens.slice().sort((a, b) => (a.x - b.x) || (a.y - b.y));
    return sc.length ? sc[0].name : "";
  }
  // fixados na primeira vez (só os que existirem instalados)
  readonly property var defaultPins: ["zen", "kitty", "org.kde.dolphin", "spotify-launcher", "obsidian"]

  property var clients: []            // saída de `hyprctl clients -j`
  property bool forceShown: false     // `quickshell ipc call dock toggle` (mostra/esconde na hora)
  property int menuOpenCount: 0       // menus de contexto abertos (seguram a dock visível)
  readonly property var pins: store.pins

  // ---------- apps ----------
  function entryFor(cls) { return cls ? DesktopEntries.heuristicLookup(cls) : null; }
  function appIdForClient(c) {
    const e = entryFor(c.class || c.initialClass);
    return e ? e.id : (c.class || "").toLowerCase();
  }
  function iconFor(appId, cls) {
    const e = DesktopEntries.byId(appId) || entryFor(cls);
    return Quickshell.iconPath(e && e.icon ? e.icon : (cls || appId).toLowerCase(), "application-x-executable");
  }
  function nameFor(appId, cls) {
    const e = DesktopEntries.byId(appId) || entryFor(cls);
    return e ? e.name : (cls || appId);
  }
  function windowsOf(appId) {
    return clients.filter(c => c.mapped !== false && c.workspace && c.workspace.id > 0 && appIdForClient(c) === appId);
  }
  // lista mostrada: fixados (na ordem) + abertos não fixados (depois do separador)
  readonly property var items: {
    const out = [];
    for (const id of pins) out.push({ appId: id, pinned: true, cls: "" });
    const seen = {};
    for (const c of clients) {
      if (!c.workspace || c.workspace.id <= 0) continue;   // ignora special workspaces
      const id = appIdForClient(c);
      if (pins.indexOf(id) >= 0 || seen[id]) continue;
      seen[id] = true;
      out.push({ appId: id, pinned: false, cls: c.class });
    }
    return out;
  }

  // ---------- ações ----------
  function dispatch(lua) { Quickshell.execDetached(["hyprctl", "dispatch", lua]); refresh.restart(); }
  function launch(appId) {
    const e = DesktopEntries.byId(appId);
    if (e) e.execute(); else Quickshell.execDetached(["sh", "-c", appId]);
  }
  // clique esquerdo: abre; se já aberto foca; com várias janelas alterna entre elas
  function activate(appId) {
    const w = windowsOf(appId).sort((a, b) => a.focusHistoryID - b.focusHistoryID);
    if (w.length === 0) { launch(appId); return; }
    const target = (w[0].focusHistoryID === 0 && w.length > 1) ? w[w.length - 1] : w[0];
    dispatch('hl.dsp.focus({ window = "address:' + target.address + '" })');
  }
  function closeAll(appId) {
    for (const c of windowsOf(appId)) dispatch('hl.dsp.window.close({ window = "address:' + c.address + '" })');
  }
  function isPinned(appId) { return pins.indexOf(appId) >= 0; }
  function togglePin(appId) {
    const p = pins.slice();
    const i = p.indexOf(appId);
    if (i >= 0) p.splice(i, 1); else p.push(appId);
    store.pins = p;
  }

  // ---------- janelas abertas ----------
  Process {
    id: clientsProc
    command: ["hyprctl", "clients", "-j"]
    stdout: StdioCollector {
      onStreamFinished: { try { root.clients = JSON.parse(text); } catch (e) {} }
    }
  }
  Timer { id: refresh; interval: 150; onTriggered: clientsProc.running = true }
  // janelas flutuantes arrastadas não geram evento; relê de vez em quando só com a dock ligada
  Timer { interval: 3000; repeat: true; running: BarSettings.dockEnabled; onTriggered: clientsProc.running = true }
  Connections {
    target: Hyprland
    function onRawEvent(ev) {
      if (!BarSettings.dockEnabled) return;
      const n = ev.name;
      if (n === "openwindow" || n === "closewindow" || n === "movewindowv2" || n === "activewindowv2"
          || n === "workspacev2" || n === "changefloatingmode" || n === "fullscreen" || n === "focusedmonv2")
        refresh.restart();
    }
  }
  Component.onCompleted: clientsProc.running = true

  // ---------- fixados (dock.json) ----------
  Timer {
    id: initPins
    interval: 1500
    onTriggered: store.pins = root.defaultPins.filter(id => DesktopEntries.byId(id) !== null)
  }
  FileView {
    id: file
    path: Quickshell.env("HOME") + "/.local/state/quickshell/dock.json"
    blockLoading: true
    printErrors: false
    watchChanges: true
    onFileChanged: reload()
    onAdapterUpdated: writeAdapter()
    onLoadFailed: (err) => {
      if (err !== FileViewError.FileNotFound) return;
      initPins.start();   // espera os .desktop carregarem
    }
    JsonAdapter {
      id: store
      property var pins: []
    }
  }
}
