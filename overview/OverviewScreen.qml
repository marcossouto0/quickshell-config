// [cabeçalho] OverviewScreen.qml — A visão geral desenhada no monitor onde ela foi aberta.
// Em cima: grade 3+2 grande com os 5 workspaces do monitor "principal".
// Embaixo: faixa pequena com os 5 workspaces do OUTRO monitor (ex.: "TRO · 6–10").
// Tudo fica numa superfície só, então arrastar pra outro monitor é só soltar na faixa.
// A tecla M troca quem fica grande e quem fica pequeno (ov.swapped).
// Calcula onde a janela arrastada vai cair (hitTest) e desenha o fantasma.
// Depende de: Overview.qml (estado `ov`), WsTile.qml, BarSettings. Usado por: overview/Overview.qml.
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Widgets
import QtQuick
import "../bar"

Item {
  id: scr
  property var ov                     // Scope Overview (estado + ações)
  property var theme
  property string font
  property var screenData             // ShellScreen deste monitor (x, y, width, height lógicos)
  property var hmon                   // HyprlandMonitor deste monitor
  property bool isFocused: true
  focus: true

  // ---------- quem aparece grande / pequeno ----------
  readonly property var otherScreen: {
    const l = Quickshell.screens.filter(s => s !== screenData);
    return l.length > 0 ? l[0] : null;
  }
  readonly property var mainScreen: ov.swapped && otherScreen ? otherScreen : screenData
  readonly property var stripScreen: !otherScreen ? null : ov.swapped ? screenData : otherScreen
  readonly property var mainMon: Hyprland.monitorFor(mainScreen)
  readonly property var stripMon: stripScreen ? Hyprland.monitorFor(stripScreen) : null
  readonly property int wsBase: ov.wsBaseFor(mainMon)
  readonly property int stripBase: stripMon ? ov.wsBaseFor(stripMon) : 0
  function activeOf(m) { return m && m.activeWorkspace ? m.activeWorkspace.id : -1; }
  function monLabel(m) {
    if (!m) return "";
    const o = m.lastIpcObject || {};
    return (o.make && o.make.length <= 4 ? o.make : (o.model || m.name)) ;
  }

  // ---------- tamanhos ----------
  readonly property real gap: 22
  readonly property real sGap: 14
  readonly property real stripAspect: stripScreen ? stripScreen.width / stripScreen.height : 1.6
  readonly property real sTileW: stripScreen ? Math.min((width - 120 - 4 * sGap) / 5, 150 * stripAspect) : 0
  readonly property real sTileH: stripScreen ? sTileW / stripAspect : 0
  readonly property real stripBlock: stripScreen ? sTileH + 34 : 0
  readonly property real mainAspect: mainScreen.width / mainScreen.height
  readonly property real tileW: Math.min((width - 2 * 60 - 2 * gap) / 3, ((height - 90 - gap - 15 - 56 - stripBlock - 60) / 2) * mainAspect)
  readonly property real tileH: tileW / mainAspect
  readonly property real scaleF: tileW / mainScreen.width
  readonly property real sScaleF: stripScreen ? sTileW / stripScreen.width : 0

  // o cursor (durante o arraste) está neste monitor?
  readonly property bool cursorHere: ov.dragAddr !== ""
  readonly property var myTarget: ov.dropTarget && ov.dropTarget.screen === scr ? ov.dropTarget : null

  Component.onCompleted: ov.registerScreen(scr)
  Component.onDestruction: ov.unregisterScreen(scr)

  // tiles registrados (WsTile chama isto) — usados pelo hitTest
  property var tileItems: []
  function registerTile(t) { tileItems = tileItems.concat([t]); }
  function unregisterTile(t) { tileItems = tileItems.filter(x => x !== t); }

  function clientsOn(wsId) { return ov.clients.filter(c => c.workspace && c.workspace.id === wsId); }
  function toplevelFor(addr) {
    for (const t of Hyprland.toplevels.values) if ("0x" + t.address === addr || t.address === addr) return t;
    return null;
  }
  function tileOrigin(i) {
    return Qt.point(i < 3 ? i * (tileW + gap) : (i - 3) * (tileW + gap) + (tileW + gap) / 2,
                    i < 3 ? 0 : tileH + gap + 15);
  }
  function iconFor(c) {
    const e = DesktopEntries.heuristicLookup(c.class);
    return Quickshell.iconPath(e && e.icon ? e.icon : c.class.toLowerCase(), "application-x-executable");
  }

  // Onde a janela arrastada cairia se solta no ponto (gx, gy)? (coordenadas = screenData + local)
  // Retorna { screen, tileItem, wsId, zone, targetAddr, rect (coords do tile), gx, gy (flutuante) }.
  // Cada tile sabe o monitor dono (mon) e a escala (sc), então serve pro grande e pro pequeno.
  function hitTest(gx, gy) {
    const lx = gx - screenData.x, ly = gy - screenData.y;
    if (lx < 0 || ly < 0 || lx >= width || ly >= height) return null;
    const c = ov.dragClient;
    for (const tile of tileItems) {
      const p = tile.mapFromItem(scr, lx, ly);
      const tx = p.x, ty = p.y;
      if (tx < 0 || ty < 0 || tx > tile.width || ty > tile.height) continue;
      const M = tile.mon, sc = tile.sc, wsId = tile.wsId;
      // ponto "real" no workspace (coordenadas globais do Hyprland)
      const wx = M.x + tx / sc, wy = M.y + ty / sc;
      const base = { screen: scr, tileItem: tile, wsId: wsId };
      if (c && c.floating) {
        const w = Math.min(c.size[0], M.width), h = Math.min(c.size[1], M.height);
        const fx = Math.max(M.x, Math.min(M.x + M.width - w, wx - w / 2));
        const fy = Math.max(M.y, Math.min(M.y + M.height - h, wy - h / 2));
        return Object.assign(base, { zone: "float", gx: fx, gy: fy,
          rect: Qt.rect((fx - M.x) * sc, (fy - M.y) * sc, w * sc, h * sc) });
      }
      // janela embaixo do cursor (flutuantes têm prioridade)
      const list = clientsOn(wsId).filter(w => !c || w.address !== c.address)
        .sort((a, b) => (b.floating ? 1 : 0) - (a.floating ? 1 : 0));
      const under = list.find(w => wx >= w.at[0] && wx <= w.at[0] + w.size[0] && wy >= w.at[1] && wy <= w.at[1] + w.size[1]);
      if (under && !under.floating) {
        const u = (wx - under.at[0]) / under.size[0], v = (wy - under.at[1]) / under.size[1];
        const r = Qt.rect((under.at[0] - M.x) * sc, (under.at[1] - M.y) * sc, under.size[0] * sc, under.size[1] * sc);
        let zone = "swap", pr = r;
        if (!(u > 0.3 && u < 0.7 && v > 0.3 && v < 0.7)) {
          const d = { left: u, right: 1 - u, top: v, bottom: 1 - v };
          zone = Object.keys(d).reduce((a, b) => d[a] <= d[b] ? a : b);
          pr = zone === "left" ? Qt.rect(r.x, r.y, r.width / 2, r.height)
             : zone === "right" ? Qt.rect(r.x + r.width / 2, r.y, r.width / 2, r.height)
             : zone === "top" ? Qt.rect(r.x, r.y, r.width, r.height / 2)
             : Qt.rect(r.x, r.y + r.height / 2, r.width, r.height / 2);
        }
        return Object.assign(base, { zone: zone, targetAddr: under.address, rect: pr });
      }
      // área vazia: só muda de workspace (se não tiver janela, ocupa o workspace todo)
      const tiled = list.filter(w => !w.floating);
      return Object.assign(base, { zone: "ws", rect: tiled.length === 0 ? Qt.rect(4, 4, tile.width - 8, tile.height - 8) : Qt.rect(0, 0, tile.width, tile.height) });
    }
    return { screen: scr, tileItem: null, zone: "none" };
  }

  // Shift + tecla da fileira de números (1..9, 0 = 10): número do workspace, ou 0.
  // Usa o scancode (evdev+8: tecla "1" = 10 ... "0" = 19) pra funcionar em ABNT2 e US,
  // já que com Shift o Qt entrega "!", "@", "¨"... conforme o layout.
  function shiftDigit(e) {
    const s = e.nativeScanCode;
    if (s >= 10 && s <= 19) return s - 9;
    const sym = [Qt.Key_Exclam, Qt.Key_At, Qt.Key_NumberSign, Qt.Key_Dollar, Qt.Key_Percent,
                 Qt.Key_AsciiCircum, Qt.Key_Ampersand, Qt.Key_Asterisk, Qt.Key_ParenLeft, Qt.Key_ParenRight];
    const i = sym.indexOf(e.key);
    if (i >= 0) return i + 1;
    if (e.key === Qt.Key_Dead_Diaeresis || e.key === Qt.Key_diaeresis) return 6; // ABNT2: Shift+6 = ¨
    return 0;
  }

  Keys.onPressed: (e) => {
    if (e.key === Qt.Key_Escape) { if (ov.dragAddr !== "") ov.cancelDrag(); else ov.close(); e.accepted = true; }
    else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Space) { ov.commit(); e.accepted = true; }
    else if (e.key === Qt.Key_M) { ov.swapped = !ov.swapped; e.accepted = true; }
    else if ((e.modifiers & Qt.ShiftModifier) && e.key !== Qt.Key_Backtab && shiftDigit(e) > 0) {
      const n = shiftDigit(e);
      if (ov.selAddress !== "") ov.moveWindow(ov.selAddress, n);
      e.accepted = true;
    }
    else if (e.key === Qt.Key_Tab || e.key === Qt.Key_Right || e.key === Qt.Key_Down) { ov.step(1); e.accepted = true; }
    else if (e.key === Qt.Key_Backtab || e.key === Qt.Key_Left || e.key === Qt.Key_Up) { ov.step(-1); e.accepted = true; }
    else if (e.key >= Qt.Key_1 && e.key <= Qt.Key_5) { ov.close(); ov.focusWorkspace(scr.wsBase + (e.key - Qt.Key_0)); e.accepted = true; }
  }
  // soltar o Alt (aberto pelo Alt+Tab) confirma a seleção.
  // Também confirma se qualquer tecla for solta e o Alt já não estiver mais pressionado.
  Keys.onReleased: (e) => {
    if (!ov.altMode || e.isAutoRepeat) return;
    if (e.key === Qt.Key_Alt || e.key === Qt.Key_AltGr || !(e.modifiers & Qt.AltModifier)) { ov.commit(); e.accepted = true; }
  }

  // fundo escurecido
  Rectangle {
    anchors.fill: parent
    color: Qt.rgba(scr.theme.bgBase.r, scr.theme.bgBase.g, scr.theme.bgBase.b, 0.9)
  }

  // clique num tile (fora das janelas) = ir pro workspace; clique fora de tudo = fechar
  MouseArea {
    anchors.fill: parent
    acceptedButtons: Qt.AllButtons
    onClicked: (m) => {
      if (m.button !== Qt.LeftButton) { ov.close(); return; }
      const t = scr.hitTest(scr.screenData.x + m.x, scr.screenData.y + m.y);
      ov.close();
      if (t && t.wsId) ov.focusWorkspace(t.wsId);
    }
  }

  Text {
    anchors.horizontalCenter: parent.horizontalCenter
    y: 40
    text: "󰕰  Visão geral  ·  " + scr.monLabel(scr.mainMon) + "  " + (scr.wsBase + 1) + "–" + (scr.wsBase + 5)
    color: scr.theme.textSecondary
    font.pixelSize: 15
    font.bold: true
    font.family: scr.font
  }

  // grade grande 3 + 2 (monitor principal)
  Item {
    id: grid
    anchors.horizontalCenter: parent.horizontalCenter
    y: 90
    width: 3 * scr.tileW + 2 * scr.gap
    height: 2 * scr.tileH + scr.gap + 15

    Repeater {
      model: ov.wsPerMonitor
      WsTile {
        required property int index
        host: scr
        wsId: scr.wsBase + index + 1
        mon: scr.mainScreen
        sc: scr.scaleF
        isActive: wsId === scr.activeOf(scr.mainMon)
        x: scr.tileOrigin(index).x
        y: scr.tileOrigin(index).y
        width: scr.tileW
        height: scr.tileH
      }
    }
  }

  // título da janela selecionada
  Rectangle {
    visible: ov.selAddress !== "" && ov.dragAddr === ""
    anchors.horizontalCenter: parent.horizontalCenter
    y: grid.y + grid.height + 10
    width: Math.min(selText.implicitWidth + 40, parent.width - 120)
    height: 36
    radius: 12
    color: scr.theme.bgBase
    border.width: 1
    border.color: scr.theme.bgBorder
    Text {
      id: selText
      anchors.centerIn: parent
      width: parent.width - 30
      horizontalAlignment: Text.AlignHCenter
      elide: Text.ElideRight
      text: {
        const c = ov.clients.find(x => x.address === ov.selAddress);
        return c ? c.class + "  —  " + c.title : "";
      }
      color: scr.theme.textPrimary
      font.pixelSize: 13
      font.family: scr.font
    }
  }

  // faixa pequena: workspaces do outro monitor
  Item {
    id: strip
    visible: scr.stripScreen !== null
    anchors.horizontalCenter: parent.horizontalCenter
    y: grid.y + grid.height + 56
    width: 5 * scr.sTileW + 4 * scr.sGap
    height: scr.stripBlock

    Text {
      x: 0; y: 0
      text: "󰍹  " + scr.monLabel(scr.stripMon) + "  " + (scr.stripBase + 1) + "–" + (scr.stripBase + 5) + "   ·   M troca"
      color: scr.theme.textMuted
      font.pixelSize: 12
      font.bold: true
      font.family: scr.font
    }
    Repeater {
      model: scr.stripScreen ? ov.wsPerMonitor : 0
      WsTile {
        required property int index
        host: scr
        small: true
        wsId: scr.stripBase + index + 1
        mon: scr.stripScreen
        sc: scr.sScaleF
        isActive: wsId === scr.activeOf(scr.stripMon)
        x: index * (scr.sTileW + scr.sGap)
        y: 24
        width: scr.sTileW
        height: scr.sTileH
      }
    }
  }

  Text {
    anchors.horizontalCenter: parent.horizontalCenter
    anchors.bottom: parent.bottom
    anchors.bottomMargin: 20
    text: ov.dragAddr !== "" ? "Centro de uma janela: trocar · bordas: colocar ao lado · área vazia: mover · faixa de baixo = outro monitor · Esc cancela"
        : "Alt+Tab avança · soltar Alt foca · clique foca · arraste pra mover · 1-5 workspace · Shift+1..0 manda a janela · M troca monitor · Esc fecha"
    color: ov.dragAddr !== "" ? scr.theme.accentGreen : scr.theme.textMuted
    font.pixelSize: 11
    font.family: scr.font
  }

  // "fantasma" da janela arrastada
  Rectangle {
    visible: scr.cursorHere && ov.dragClient !== null
    z: 100
    width: ov.dragClient ? Math.min(220, Math.max(80, ov.dragClient.size[0] * scr.scaleF * 0.6)) : 0
    height: ov.dragClient ? Math.min(140, Math.max(50, ov.dragClient.size[1] * scr.scaleF * 0.6)) : 0
    x: ov.dragGX - scr.screenData.x - width / 2
    y: ov.dragGY - scr.screenData.y - height / 2
    radius: 10
    color: Qt.rgba(scr.theme.accentPrimary.r, scr.theme.accentPrimary.g, scr.theme.accentPrimary.b, 0.25)
    border.width: 2
    border.color: scr.theme.accentPrimary
    Column {
      anchors.centerIn: parent
      spacing: 4
      IconImage {
        anchors.horizontalCenter: parent.horizontalCenter
        implicitSize: 24
        source: ov.dragClient ? scr.iconFor(ov.dragClient) : ""
      }
      Text {
        width: 200
        horizontalAlignment: Text.AlignHCenter
        elide: Text.ElideRight
        text: ov.dragClient ? ov.dragClient.title : ""
        color: scr.theme.textPrimary
        font.pixelSize: 11
        font.family: scr.font
      }
    }
  }
}
