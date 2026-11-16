import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Widgets
import QtQuick
import "../bar"

// Conteúdo da visão geral em UM monitor (criado só enquanto aberta).
// Grade 3+2 com os 5 workspaces deste monitor; cada janela é desenhada na
// posição/tamanho reais (escalados). Usado por: overview/Overview.qml.
Item {
  id: scr
  property var ov                     // o Scope Overview (estado + ações)
  property var theme
  property string font
  property var screenData             // ShellScreen
  property var hmon                   // HyprlandMonitor
  property bool isFocused: false
  focus: true

  readonly property int wsBase: ov.wsBaseFor(hmon)
  readonly property int activeWs: hmon && hmon.activeWorkspace ? hmon.activeWorkspace.id : -1
  readonly property real gap: 22
  readonly property real tileW: Math.min((width - 2 * 60 - 2 * gap) / 3, ((height - 190 - gap) / 2) * screenData.width / screenData.height)
  readonly property real tileH: tileW * screenData.height / screenData.width
  readonly property real scaleF: tileW / screenData.width

  // janela sendo arrastada
  property string dragAddr: ""
  property var dragClient: null

  function clientsOn(wsId) { return ov.clients.filter(c => c.workspace && c.workspace.id === wsId); }
  function toplevelFor(addr) {
    const all = Hyprland.toplevels.values;
    for (const t of all) if ("0x" + t.address === addr || t.address === addr) return t;
    return null;
  }
  function tileAt(gx, gy) {
    for (let i = 0; i < tiles.count; i++) {
      const t = tiles.itemAt(i);
      const p = t.mapFromItem(scr, gx, gy);
      if (p.x >= 0 && p.y >= 0 && p.x <= t.width && p.y <= t.height) return t;
    }
    return null;
  }

  Keys.onPressed: (e) => {
    if (e.key === Qt.Key_Escape) { ov.close(); e.accepted = true; }
    else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Space) { ov.commit(); e.accepted = true; }
    else if (e.key === Qt.Key_Tab || e.key === Qt.Key_Right || e.key === Qt.Key_Down) { ov.step(1); e.accepted = true; }
    else if (e.key === Qt.Key_Backtab || e.key === Qt.Key_Left || e.key === Qt.Key_Up) { ov.step(-1); e.accepted = true; }
    else if (e.key >= Qt.Key_1 && e.key <= Qt.Key_5) { ov.close(); ov.focusWorkspace(scr.wsBase + (e.key - Qt.Key_0)); e.accepted = true; }
  }
  // soltar o Alt (aberto pelo Alt+Tab) foca a janela selecionada
  Keys.onReleased: (e) => {
    if (ov.altMode && (e.key === Qt.Key_Alt || e.key === Qt.Key_AltGr || e.key === Qt.Key_Meta)) { ov.commit(); e.accepted = true; }
  }

  // fundo escurecido: clique fora fecha
  Rectangle {
    anchors.fill: parent
    color: Qt.rgba(scr.theme.bgBase.r, scr.theme.bgBase.g, scr.theme.bgBase.b, 0.9)
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onClicked: ov.close() }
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
        readonly property bool dropHover: scr.dragAddr !== "" && hoverTile === tile
        readonly property var wsClients: scr.clientsOn(wsId)
        x: index < 3 ? index * (scr.tileW + scr.gap) : (index - 3) * (scr.tileW + scr.gap) + (scr.tileW + scr.gap) / 2
        y: index < 3 ? 0 : scr.tileH + scr.gap + 15
        width: scr.tileW
        height: scr.tileH
        radius: 14
        color: Qt.rgba(scr.theme.bgSurface.r, scr.theme.bgSurface.g, scr.theme.bgSurface.b, 0.85)
        border.width: dropHover || isActive ? 2 : 1
        border.color: dropHover ? scr.theme.accentGreen : isActive ? scr.theme.accentPrimary : scr.theme.bgBorder
        clip: true

        // clique no fundo do workspace: ir pra ele
        MouseArea {
          anchors.fill: parent
          cursorShape: Qt.PointingHandCursor
          onClicked: { ov.close(); ov.focusWorkspace(tile.wsId); }
        }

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
            opacity: scr.dragAddr === modelData.address ? 0.35 : 1

            // borda (seleção / hover) por cima da miniatura
            Rectangle {
              anchors.fill: parent
              radius: 8
              color: "transparent"
              border.width: wItem.selected ? 3 : 1
              border.color: wItem.selected ? scr.theme.accentPrimary : wArea.containsMouse ? scr.theme.textMuted : scr.theme.bgBorder
              z: 2
            }
            ClippingRectangle {
              anchors.fill: parent
              anchors.margins: 1
              radius: 7
              color: scr.theme.bgBase
              z: 1
              // miniatura ao vivo (BarSettings.overviewLive); senão só ícone + título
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
                  source: Quickshell.iconPath(DesktopEntries.heuristicLookup(wItem.modelData.class)?.icon ?? wItem.modelData.class.toLowerCase(), "application-x-executable")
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
            // ícone pequeno no canto
            IconImage {
              z: 3
              visible: shot.visible && shot.hasContent
              x: 4; y: parent.height - height - 4
              implicitSize: 18
              source: Quickshell.iconPath(DesktopEntries.heuristicLookup(wItem.modelData.class)?.icon ?? wItem.modelData.class.toLowerCase(), "application-x-executable")
            }

            MouseArea {
              id: wArea
              z: 4
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: scr.dragAddr !== "" ? Qt.ClosedHandCursor : Qt.PointingHandCursor
              property point start
              onPressed: (m) => start = Qt.point(m.x, m.y)
              onPositionChanged: (m) => {
                if (!pressed) return;
                const p = mapToItem(scr, m.x, m.y);
                if (scr.dragAddr === "" && Math.abs(m.x - start.x) + Math.abs(m.y - start.y) > 8) {
                  scr.dragAddr = wItem.modelData.address;
                  scr.dragClient = wItem.modelData;
                  proxy.width = Math.min(wItem.width, 260);
                  proxy.height = Math.min(wItem.height, 160);
                }
                if (scr.dragAddr !== "") {
                  proxy.x = p.x - proxy.width / 2;
                  proxy.y = p.y - proxy.height / 2;
                  scr.hoverTile = scr.tileAt(p.x, p.y);
                }
              }
              onReleased: (m) => {
                if (scr.dragAddr !== "") {
                  const t = scr.hoverTile;
                  if (t && t.wsId !== wItem.modelData.workspace.id) ov.moveWindow(scr.dragAddr, t.wsId);
                  scr.dragAddr = ""; scr.dragClient = null; scr.hoverTile = null;
                }
              }
              onClicked: (m) => {
                if (scr.dragAddr === "" && Math.abs(m.x - start.x) + Math.abs(m.y - start.y) <= 8) {
                  ov.close();
                  ov.focusWindow(wItem.modelData.address);
                }
              }
            }
          }
        }

        // rótulo do workspace
        Rectangle {
          anchors.left: parent.left
          anchors.top: parent.top
          anchors.margins: 8
          width: 26; height: 22; radius: 8
          z: 5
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
  property var hoverTile: null

  // título da janela selecionada
  Rectangle {
    visible: scr.isFocused && ov.selAddress !== ""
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
    text: "Alt+Tab avança · soltar Alt foca · clique foca · arraste pra mover · 1-5 workspace · Esc fecha"
    color: scr.theme.textMuted
    font.pixelSize: 11
    font.family: scr.font
  }

  // "fantasma" da janela arrastada
  Rectangle {
    id: proxy
    visible: scr.dragAddr !== ""
    z: 100
    radius: 10
    color: Qt.rgba(scr.theme.accentPrimary.r, scr.theme.accentPrimary.g, scr.theme.accentPrimary.b, 0.25)
    border.width: 2
    border.color: scr.theme.accentPrimary
    Text {
      anchors.centerIn: parent
      width: parent.width - 12
      horizontalAlignment: Text.AlignHCenter
      elide: Text.ElideRight
      text: scr.dragClient ? scr.dragClient.title : ""
      color: scr.theme.textPrimary
      font.pixelSize: 11
      font.family: scr.font
    }
  }
}
