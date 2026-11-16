// [cabeçalho] Overview.qml — Visão geral dos workspaces (Alt+Tab): estado, IPC e ações no Hyprland.
// O desenho de cada monitor fica em OverviewScreen.qml (criado só enquanto aberta).
// Depende de: hyprctl (clients -j, dispatch/eval em Lua), bar/BarSettings.qml.
// Usado em: shell.qml. Atalhos em ~/.config/hypr/config/binds.lua (submap "overview").
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick
import "../bar"

// Como funciona:
//  - Alt+Tab (binds.lua) chama `altTab` e entra no submap "overview" do Hyprland.
//    Nesse submap, Alt+Tab/Alt+Shift+Tab avançam, Esc fecha e Enter confirma
//    mesmo se o Quickshell não estiver com o teclado (reforço).
//  - Com o foco de teclado (exclusivo, só enquanto aberta), o QML também trata
//    Esc/Enter/setas/1-5 e SOLTAR O ALT (confirma a janela selecionada).
//    O Hyprland não dispara bind de "soltar Alt" depois de um combo, por isso
//    isso precisa ser feito aqui.
//  - Arrastar: o estado do arraste fica aqui (compartilhado entre os monitores),
//    então dá pra soltar a janela num workspace do outro monitor.
//    Zonas ao soltar sobre outra janela: centro = trocar de lugar;
//    esquerda/direita/cima/baixo = colocar a janela desse lado (dwindle "preselect").
//    Em área vazia do workspace = só mover. Janela flutuante = vai pro ponto solto.
//
// IPC: quickshell ipc call overview toggle | open | close | altTab | altTabPrev | commit | drop <endereço> <ws> <zona> <alvo>
Scope {
  id: root
  property var theme: DefaultTheme {}
  property string font: "JetBrains Mono Nerd Font"

  readonly property int wsPerMonitor: 5
  property bool open: false
  property bool altMode: false        // aberto pelo Alt+Tab: soltar Alt confirma
  property bool submapActive: false   // binds.lua entrou no submap "overview"
  property var clients: []            // saída de `hyprctl clients -j`
  property var order: []              // endereços em ordem de uso (monitor focado)
  property int sel: 0
  property string pendingAction: ""
  readonly property string selAddress: order.length > 0 ? order[Math.max(0, Math.min(sel, order.length - 1))] : ""

  // ---------- arraste (compartilhado entre monitores) ----------
  property var dragClient: null        // objeto do `hyprctl clients -j`
  readonly property string dragAddr: dragClient ? dragClient.address : ""
  property real dragGX: 0              // posição do cursor em coordenadas globais
  property real dragGY: 0
  property bool dragPending: false     // o arraste saiu do monitor de origem e o Wayland cancelou: clique pra soltar
  property var dropTarget: null        // { screen, wsId, targetAddr, zone, rect } calculado por OverviewScreen.hitTest
  property var screens: []             // OverviewScreen registrados

  function registerScreen(s) { screens = screens.concat([s]); }
  function unregisterScreen(s) { screens = screens.filter(x => x !== s); }

  property var dragOrigin: null        // OverviewScreen onde o arraste começou
  property bool finishPending: false   // soltou fora do monitor de origem: espera a posição real do cursor

  function startDrag(c, gx, gy, origin) { dragClient = c; dragOrigin = origin || null; dragPending = false; updateDrag(gx, gy); }
  function updateDrag(gx, gy) {
    dragGX = gx; dragGY = gy;
    let t = null;
    for (const s of screens) { t = s.hitTest(gx, gy); if (t) break; }
    dropTarget = t;
  }
  function cancelDrag() { dragClient = null; dragOrigin = null; dropTarget = null; dragPending = false; finishPending = false; }
  // Soltou o botão. No mesmo monitor a posição do evento é confiável; se o cursor
  // saiu do monitor de origem, pergunta a posição real ao Hyprland (`hyprctl cursorpos`).
  function releaseDrag(gx, gy) {
    if (!dragClient) return;
    const o = dragOrigin;
    const inside = o && gx >= o.screenData.x && gx < o.screenData.x + o.screenData.width
                     && gy >= o.screenData.y && gy < o.screenData.y + o.screenData.height;
    if (inside && dropTarget && dropTarget.screen === o) { finishDrag(gx, gy); return; }
    finishPending = true;
    cursorProc.running = true;
    finishFallback.restart();
  }
  function finishDrag(gx, gy) {
    if (!dragClient) return;
    updateDrag(gx, gy);
    const c = dragClient, t = dropTarget;
    cancelDrag();
    if (t) applyDrop(c, t);
  }

  // ---------- comandos do Hyprland (config em Lua) ----------
  function dispatch(lua) { Quickshell.execDetached(["hyprctl", "dispatch", lua]); }
  // vários dispatchers em sequência numa chamada só
  function evalLua(lua) { Quickshell.execDetached(["hyprctl", "eval", lua]); }
  function sel_(addr) { return '"address:' + addr + '"'; }
  function focusWindow(addr) { dispatch('hl.dsp.focus({ window = ' + sel_(addr) + ' })'); }
  function focusWorkspace(id) { dispatch('hl.dsp.focus({ workspace = "' + id + '" })'); }
  function moveWindow(addr, id) {
    dispatch('hl.dsp.window.move({ window = ' + sel_(addr) + ', workspace = "' + id + '", follow = false })');
    refreshTimer.restart();
  }

  function applyDrop(c, t) {
    const A = sel_(c.address);
    const sameWs = c.workspace.id === t.wsId;
    let lua = "";
    if (t.zone === "float") {
      // flutuante: muda de workspace (se preciso) e vai pro ponto onde foi solta
      if (!sameWs) lua += 'hl.dispatch(hl.dsp.window.move({ window = ' + A + ', workspace = "' + t.wsId + '", follow = false }))\n';
      lua += 'hl.dispatch(hl.dsp.window.move({ window = ' + A + ', x = ' + Math.round(t.gx) + ', y = ' + Math.round(t.gy) + ', relative = false }))';
    } else if (t.zone === "swap") {
      lua = 'hl.dispatch(hl.dsp.window.swap({ window = ' + A + ', target = ' + sel_(t.targetAddr) + ' }))';
    } else if (t.zone === "left" || t.zone === "right" || t.zone === "top" || t.zone === "bottom") {
      // dwindle: tira a janela (se for o mesmo workspace), foca o alvo, pré-seleciona o lado e devolve
      const dir = { left: "l", right: "r", top: "u", bottom: "d" }[t.zone];
      if (sameWs) lua += 'hl.dispatch(hl.dsp.window.move({ window = ' + A + ', workspace = "special:qsoverview", follow = false }))\n';
      lua += 'hl.dispatch(hl.dsp.focus({ window = ' + sel_(t.targetAddr) + ' }))\n';
      lua += 'hl.dispatch(hl.dsp.layout("preselect ' + dir + '"))\n';
      lua += 'hl.dispatch(hl.dsp.window.move({ window = ' + A + ', workspace = "' + t.wsId + '", follow = false }))';
    } else if (t.zone === "ws") {
      if (sameWs) return;
      lua = 'hl.dispatch(hl.dsp.window.move({ window = ' + A + ', workspace = "' + t.wsId + '", follow = false }))';
    }
    if (lua !== "") { evalLua(lua); refreshTimer.restart(); }
  }

  // ---------- seleção / abrir / fechar ----------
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
  function show(action) { pendingAction = action; clientsProc.running = true; }
  function close() {
    open = false; altMode = false; cancelDrag();
    if (submapActive) { submapActive = false; dispatch('hl.dsp.submap("reset")'); }
  }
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
    // Alt+Tab: abre (ou avança a seleção se já estiver aberto). binds.lua já entrou no submap.
    function altTab(): void { root.submapActive = true; if (root.open) { root.altMode = true; root.step(1); } else root.show("altTab"); }
    function altTabPrev(): void { root.submapActive = true; if (root.open) { root.altMode = true; root.step(-1); } else root.show("altTabPrev"); }
    function commit(): void { if (root.open) root.commit(); else root.close(); }
    // arrumar uma janela como se fosse arrastada (útil pra scripts/testes; use com a visão geral aberta):
    // zone = ws | swap | left | right | top | bottom ; target = endereço da outra janela (swap/lados)
    function drop(address: string, workspace: int, zone: string, target: string): void {
      const c = root.clients.find(x => x.address === address);
      if (c) root.applyDrop(c, { wsId: workspace, zone: zone, targetAddr: target });
    }
  }

  Process {
    id: clientsProc
    command: ["hyprctl", "clients", "-j"]
    stdout: StdioCollector {
      onStreamFinished: {
        try { root.clients = JSON.parse(text); } catch (e) { root.clients = []; }
        const act = root.pendingAction;
        root.pendingAction = "";
        if (act === "") return;              // só atualização depois de mover janela
        root.buildOrder();
        if (act === "altTab") { root.altMode = true; root.sel = root.order.length > 1 ? 1 : 0; }
        else if (act === "altTabPrev") { root.altMode = true; root.sel = Math.max(0, root.order.length - 1); }
        else { root.altMode = false; root.sel = 0; }
        root.open = true;
      }
    }
  }
  // Posição global do cursor durante o arraste, direto do Hyprland. Necessário porque
  // cada monitor é uma superfície separada: ao cruzar pro outro monitor os eventos
  // de mouse podem parar de chegar (ou chegar com coordenadas erradas) na origem.
  Process {
    id: cursorProc
    command: ["hyprctl", "cursorpos", "-j"]
    stdout: StdioCollector {
      onStreamFinished: {
        let p = null;
        try { p = JSON.parse(text); } catch (e) {}
        if (!p || !root.dragClient) return;
        if (root.finishPending) { finishFallback.stop(); root.finishDrag(p.x, p.y); }
        else root.updateDrag(p.x, p.y);
      }
    }
  }
  Timer {
    interval: 40
    repeat: true
    running: root.dragClient !== null && !root.finishPending
    onTriggered: if (!cursorProc.running) cursorProc.running = true
  }
  // se o hyprctl não responder, solta onde o cursor foi visto por último
  Timer { id: finishFallback; interval: 400; onTriggered: if (root.finishPending) root.finishDrag(root.dragGX, root.dragGY) }

  // depois de mover janelas, relê a lista (dwindle leva um instante pra reorganizar)
  Timer { id: refreshTimer; interval: 250; onTriggered: clientsProc.running = true }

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
      // teclado exclusivo só no monitor focado (a janela só existe enquanto aberta)
      WlrLayershell.keyboardFocus: isFocused ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
      anchors { top: true; bottom: true; left: true; right: true }

      Loader {
        id: loader
        anchors.fill: parent
        active: root.open
        focus: true                      // sem isso o item carregado nunca recebe teclas
        onLoaded: item.forceActiveFocus()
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
