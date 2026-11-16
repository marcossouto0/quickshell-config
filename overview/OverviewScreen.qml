// [cabeçalho] OverviewScreen.qml — Visão geral em UM monitor (criada só enquanto aberta).
// Grade 3+2 com os 5 workspaces deste monitor; cada janela aparece na posição/tamanho
// reais (escalados), com miniatura ao vivo. Calcula onde a janela arrastada vai cair
// (hitTest) e desenha a prévia. Depende de: Overview.qml (estado `ov`), BarSettings.
// Usado por: overview/Overview.qml.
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
  property var screenData             // ShellScreen (x, y, width, height lógicos)
  property var hmon                   // HyprlandMonitor
  property bool isFocused: false
  focus: true

  readonly property int wsBase: ov.wsBaseFor(hmon)
  readonly property int activeWs: hmon && hmon.activeWorkspace ? hmon.activeWorkspace.id : -1
  readonly property real gap: 22
  readonly property real tileW: Math.min((width - 2 * 60 - 2 * gap) / 3, ((height - 190 - gap) / 2) * screenData.width / screenData.height)
  readonly property real tileH: tileW * screenData.height / screenData.width
  readonly property real scaleF: tileW / screenData.width
  // o cursor (durante o arraste) está neste monitor?
  readonly property bool cursorHere: ov.dragAddr !== "" && ov.dragGX >= screenData.x && ov.dragGX < screenData.x + screenData.width
                                     && ov.dragGY >= screenData.y && ov.dragGY < screenData.y + screenData.height
  readonly property var myTarget: ov.dropTarget && ov.dropTarget.screen === scr ? ov.dropTarget : null

  Component.onCompleted: ov.registerScreen(scr)
  Component.onDestruction: ov.unregisterScreen(scr)

  function clientsOn(wsId) { return ov.clients.filter(c => c.workspace && c.workspace.id === wsId); }
  function toplevelFor(addr) {
    for (const t of Hyprland.toplevels.values) if ("0x" + t.address === addr || t.address === addr) return t;
    return null;
  }
  function tileOrigin(i) {
    return Qt.point(grid.x + (i < 3 ? i * (tileW + gap) : (i - 3) * (tileW + gap) + (tileW + gap) / 2),
                    grid.y + (i < 3 ? 0 : tileH + gap + 15));
  }
  function iconFor(c) {
    const e = DesktopEntries.heuristicLookup(c.class);
    return Quickshell.iconPath(e && e.icon ? e.icon : c.class.toLowerCase(), "application-x-executable");
  }

  // Onde a janela arrastada cairia se solta no ponto global (gx, gy)? null = fora deste monitor.
  // Retorna { screen, wsId, zone, targetAddr, rect (coords do tile), gx, gy (pra flutuante) }.
  function hitTest(gx, gy) {
    const lx = gx - screenData.x, ly = gy - screenData.y;
    if (lx < 0 || ly < 0 || lx >= width || ly >= height) return null;
    const c = ov.dragClient;
    for (let i = 0; i < ov.wsPerMonitor; i++) {
      const o = tileOrigin(i);
      const tx = lx - o.x, ty = ly - o.y;
      if (tx < 0 || ty < 0 || tx > tileW || ty > tileH) continue;
      const wsId = wsBase + i + 1;
      // ponto "real" no workspace (coordenadas globais do Hyprland)
      const wx = screenData.x + tx / scaleF, wy = screenData.y + ty / scaleF;
      const base = { screen: scr, wsId: wsId, tile: i };
      if (c && c.floating) {
        const fx = Math.max(screenData.x, Math.min(screenData.x + screenData.width - c.size[0], wx - c.size[0] / 2));
        const fy = Math.max(screenData.y, Math.min(screenData.y + screenData.height - c.size[1], wy - c.size[1] / 2));
        return Object.assign(base, { zone: "float", gx: fx, gy: fy,
          rect: Qt.rect((fx - screenData.x) * scaleF, (fy - screenData.y) * scaleF, c.size[0] * scaleF, c.size[1] * scaleF) });
      }
      // janela embaixo do cursor (flutuantes têm prioridade)
      const list = clientsOn(wsId).filter(w => !c || w.address !== c.address)
        .sort((a, b) => (b.floating ? 1 : 0) - (a.floating ? 1 : 0));
      const under = list.find(w => wx >= w.at[0] && wx <= w.at[0] + w.size[0] && wy >= w.at[1] && wy <= w.at[1] + w.size[1]);
      if (under && !under.floating) {
        const u = (wx - under.at[0]) / under.size[0], v = (wy - under.at[1]) / under.size[1];
        const r = Qt.rect((under.at[0] - screenData.x) * scaleF, (under.at[1] - screenData.y) * scaleF, under.size[0] * scaleF, under.size[1] * scaleF);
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
      return Object.assign(base, { zone: "ws", rect: tiled.length === 0 ? Qt.rect(6, 6, tileW - 12, tileH - 12) : Qt.rect(0, 0, tileW, tileH) });
    }
    return Object.assign({ screen: scr, zone: "none" }, {});
  }

  Keys.onPressed: (e) => {
    if (e.key === Qt.Key_Escape) { ov.close(); e.accepted = true; }
    else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Space) { ov.commit(); e.accepted = true; }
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

  // fundo escurecido: clique fora fecha (ou solta a janela, se o arraste veio do outro monitor)
  Rectangle {
    anchors.fill: parent
    color: Qt.rgba(scr.theme.bgBase.r, scr.theme.bgBase.g, scr.theme.bgBase.b, 0.9)
  }

  // Captura o mouse no monitor todo: cliques, e o "arraste vindo do outro monitor".
  MouseArea {
    id: bgArea
    anchors.fill: parent
    acceptedButtons: Qt.AllButtons
    hoverEnabled: true
    onPositionChanged: (m) => { if (ov.dragPending) ov.updateDrag(scr.screenData.x + m.x, scr.screenData.y + m.y); }
    onClicked: (m) => {
      const gx = scr.screenData.x + m.x, gy = scr.screenData.y + m.y;
      if (ov.dragPending) { ov.finishDrag(gx, gy); return; }
      if (m.button !== Qt.LeftButton) { ov.close(); return; }
      const t = scr.hitTest(gx, gy);
      if (t && t.wsId) { ov.close(); ov.focusWorkspace(t.wsId); }
      else ov.close();
    }
  }

  Text {
    anchors.horizontalCenter: parent.horizontalCenter
    y: 40
    text: "󰕰  Visão geral" + (scr.hmon ? "  ·  " + scr.hmon.name : "")
    color: scr.theme.textSecondary
    font.pixelSize: 15
    font.bold: true
    font.family: scr.font
  }

  // grade 3 + 2
  Item {
    id: grid
    anchors.horizontalCenter: parent.horizontalCenter
    y: 90
    width: 3 * scr.tileW + 2 * scr.gap
    height: 2 * scr.tileH + scr.gap + 30

    Repeater {
      id: tiles
      model: ov.wsPerMonitor
      Rectangle {
        id: tile
        required property int index
        readonly property int wsId: scr.wsBase + index + 1
        readonly property bool isActive: wsId === scr.activeWs
        readonly property bool dropHere: scr.myTarget !== null && scr.myTarget.tile === index
        readonly property var wsClients: scr.clientsOn(wsId)
        x: scr.tileOrigin(index).x - grid.x
        y: scr.tileOrigin(index).y - grid.y
        width: scr.tileW
        height: scr.tileH
        radius: 14
        color: Qt.rgba(scr.theme.bgSurface.r, scr.theme.bgSurface.g, scr.theme.bgSurface.b, 0.85)
        border.width: dropHere || isActive ? 2 : 1
        border.color: dropHere ? scr.theme.accentGreen : isActive ? scr.theme.accentPrimary : scr.theme.bgBorder
        clip: true

        Text {
          anchors.centerIn: parent
          visible: tile.wsClients.length === 0
          text: "vazio"
          color: scr.theme.textMuted
          font.pixelSize: 12
          font.family: scr.font
        }

        // janelas na posição real (escalada); flutuantes por cima
        Repeater {
          model: tile.wsClients.slice().sort((a, b) => (a.floating ? 1 : 0) - (b.floating ? 1 : 0))
          Item {
            id: wItem
            required property var modelData
            readonly property bool selected: ov.selAddress === modelData.address
            readonly property var toplevel: scr.toplevelFor(modelData.address)
            x: (modelData.at[0] - scr.screenData.x) * scr.scaleF
            y: (modelData.at[1] - scr.screenData.y) * scr.scaleF
            width: Math.max(24, modelData.size[0] * scr.scaleF)
            height: Math.max(18, modelData.size[1] * scr.scaleF)
            opacity: ov.dragAddr === modelData.address ? 0.3 : 1

            ClippingRectangle {
              anchors.fill: parent
              anchors.margins: 1
              radius: 7
              color: scr.theme.bgBase
              // miniatura ao vivo (BarSettings.overviewLive); senão ícone + título
              ScreencopyView {
                id: shot
                anchors.fill: parent
                visible: BarSettings.overviewLive && wItem.toplevel !== null && wItem.toplevel.wayland !== null
                captureSource: visible ? wItem.toplevel.wayland : null
                live: true
              }
              Column {
                anchors.centerIn: parent
                visible: !shot.visible || !shot.hasContent
                spacing: 4
                IconImage {
                  anchors.horizontalCenter: parent.horizontalCenter
                  implicitSize: Math.min(40, wItem.height * 0.45)
                  source: scr.iconFor(wItem.modelData)
                }
                Text {
                  width: wItem.width - 12
                  horizontalAlignment: Text.AlignHCenter
                  elide: Text.ElideRight
                  text: wItem.modelData.title
                  color: scr.theme.textSecondary
                  font.pixelSize: 10
                  font.family: scr.font
                }
              }
            }
            IconImage {
              visible: shot.visible && shot.hasContent
              x: 4; y: parent.height - height - 4
              implicitSize: 18
              source: scr.iconFor(wItem.modelData)
            }
            // borda (seleção / hover)
            Rectangle {
              anchors.fill: parent
              radius: 8
              color: "transparent"
              border.width: wItem.selected ? 3 : 1
              border.color: wItem.selected ? scr.theme.accentPrimary : wArea.containsMouse ? scr.theme.textMuted : scr.theme.bgBorder
            }

            MouseArea {
              id: wArea
              anchors.fill: parent
              hoverEnabled: true
              preventStealing: true
              cursorShape: ov.dragAddr !== "" ? Qt.ClosedHandCursor : Qt.PointingHandCursor
              property point start
              property bool moved: false
              function globalOf(m) { const p = mapToItem(scr, m.x, m.y); return Qt.point(scr.screenData.x + p.x, scr.screenData.y + p.y); }
              onPressed: (m) => { start = Qt.point(m.x, m.y); moved = false; }
              onPositionChanged: (m) => {
                if (!pressed) return;
                const g = globalOf(m);
                if (!moved && Math.abs(m.x - start.x) + Math.abs(m.y - start.y) > 8) { moved = true; ov.startDrag(wItem.modelData, g.x, g.y, scr); }
                if (moved) ov.updateDrag(g.x, g.y);
              }
              onReleased: (m) => {
                if (moved) { const g = globalOf(m); ov.releaseDrag(g.x, g.y); }
                else { ov.close(); ov.focusWindow(wItem.modelData.address); }
              }
              // o compositor tirou o ponteiro desta superfície (cursor foi pro outro monitor):
              // mantém o arraste e solta com um clique lá
              onCanceled: if (moved && ov.dragAddr !== "" && !ov.finishPending) ov.dragPending = true
            }
          }
        }

        // prévia de onde a janela vai ficar
        Rectangle {
          visible: tile.dropHere && scr.myTarget.zone !== "none"
          x: visible ? scr.myTarget.rect.x : 0
          y: visible ? scr.myTarget.rect.y : 0
          width: visible ? scr.myTarget.rect.width : 0
          height: visible ? scr.myTarget.rect.height : 0
          radius: 8
          color: Qt.rgba(scr.theme.accentGreen.r, scr.theme.accentGreen.g, scr.theme.accentGreen.b, scr.myTarget && scr.myTarget.zone === "ws" ? 0.10 : 0.28)
          border.width: 2
          border.color: scr.theme.accentGreen
          Behavior on x { NumberAnimation { duration: 90 } }
          Behavior on y { NumberAnimation { duration: 90 } }
          Behavior on width { NumberAnimation { duration: 90 } }
          Behavior on height { NumberAnimation { duration: 90 } }
          Text {
            anchors.centerIn: parent
            visible: parent.width > 70
            text: {
              const z = scr.myTarget ? scr.myTarget.zone : "";
              return z === "swap" ? "󰓡 trocar" : z === "left" ? "\uf060 esquerda" : z === "right" ? "direita \uf061"
                   : z === "top" ? "\uf062 em cima" : z === "bottom" ? "\uf063 embaixo" : z === "float" ? "soltar aqui" : "mover pra cá";
            }
            color: scr.theme.textPrimary
            font.pixelSize: 11
            font.bold: true
            font.family: scr.font
          }
        }

        // rótulo do workspace
        Rectangle {
          anchors.left: parent.left
          anchors.top: parent.top
          anchors.margins: 8
          width: 26; height: 22; radius: 8
          color: tile.isActive ? scr.theme.accentPrimary : Qt.rgba(scr.theme.bgBase.r, scr.theme.bgBase.g, scr.theme.bgBase.b, 0.85)
          Text {
            anchors.centerIn: parent
            text: tile.index + 1
            color: tile.isActive ? scr.theme.bgBase : scr.theme.textPrimary
            font.pixelSize: 12
            font.bold: true
            font.family: scr.font
          }
        }
      }
    }
  }

  // título da janela selecionada
  Rectangle {
    visible: scr.isFocused && ov.selAddress !== "" && ov.dragAddr === ""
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
  Text {
    anchors.horizontalCenter: parent.horizontalCenter
    anchors.bottom: parent.bottom
    anchors.bottomMargin: 24
    text: ov.dragPending || (ov.dragAddr !== "" && ov.dragOrigin !== scr) ? "Solte (ou clique) onde quer deixar a janela · botão direito/Esc cancela"
        : ov.dragAddr !== "" ? "Centro de uma janela: trocar · bordas: colocar ao lado · área vazia: mover · funciona no outro monitor também"
        : "Alt+Tab avança · soltar Alt foca · clique foca · arraste pra mover/arrumar · 1-5 workspace · Esc fecha"
    color: ov.dragAddr !== "" ? scr.theme.accentGreen : scr.theme.textMuted
    font.pixelSize: 11
    font.family: scr.font
  }

  // Durante um arraste vindo do OUTRO monitor: esta camada fica por cima de tudo,
  // acompanha o cursor e solta a janela no clique/soltar (sem focar janelas por baixo).
  MouseArea {
    z: 90
    anchors.fill: parent
    visible: ov.dragAddr !== "" && ov.dragOrigin !== scr
    acceptedButtons: Qt.AllButtons
    hoverEnabled: true
    onPositionChanged: (m) => { if (!ov.finishPending) ov.updateDrag(scr.screenData.x + m.x, scr.screenData.y + m.y); }
    onPressed: (m) => {
      if (m.button !== Qt.LeftButton) { ov.cancelDrag(); return; }
      ov.finishDrag(scr.screenData.x + m.x, scr.screenData.y + m.y);
    }
  }

  // "fantasma" da janela arrastada, desenhado no monitor onde o cursor está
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
