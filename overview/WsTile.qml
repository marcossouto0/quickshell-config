// [cabeçalho] WsTile.qml — Um workspace desenhado na visão geral (grande ou pequeno).
// Mostra as janelas na posição/tamanho reais (escalados por `sc`), com miniatura ao vivo,
// a caixa verde de prévia do arraste e o número do workspace. Serve tanto pros workspaces
// do monitor principal (grade grande) quanto pros do outro monitor (faixa pequena embaixo).
// `mon` = geometria do monitor DONO desse workspace (ShellScreen: x, y, width, height).
// Usado por: overview/OverviewScreen.qml (que faz o hitTest; aqui ela se chama `host`).
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Widgets
import QtQuick
import "../bar"

Rectangle {
  id: tile
  property var host                     // OverviewScreen (tema, fonte, funções)
  property var ov: host.ov
  property int wsId
  property var mon                     // ShellScreen do monitor dono do workspace
  property real sc: 0.1                // escala: px do tile por px real
  property bool isActive: false
  property bool small: false
  readonly property bool dropHere: host.myTarget !== null && host.myTarget.tileItem === tile
  readonly property var wsClients: host.clientsOn(wsId)

  radius: small ? 10 : 14
  color: Qt.rgba(host.theme.bgSurface.r, host.theme.bgSurface.g, host.theme.bgSurface.b, 0.85)
  border.width: dropHere || isActive ? 2 : 1
  border.color: dropHere ? host.theme.accentGreen : isActive ? host.theme.accentPrimary : host.theme.bgBorder
  clip: true

  Component.onCompleted: host.registerTile(tile)
  Component.onDestruction: if (host) host.unregisterTile(tile)

  Text {
    anchors.centerIn: parent
    visible: tile.wsClients.length === 0
    text: "vazio"
    color: host.theme.textMuted
    font.pixelSize: tile.small ? 10 : 12
    font.family: host.font
  }

  // janelas na posição real (escalada); flutuantes por cima
  Repeater {
    model: tile.wsClients.slice().sort((a, b) => (a.floating ? 1 : 0) - (b.floating ? 1 : 0))
    Item {
      id: wItem
      required property var modelData
      readonly property bool selected: ov.selAddress === modelData.address
      readonly property var toplevel: host.toplevelFor(modelData.address)
      x: (modelData.at[0] - tile.mon.x) * tile.sc
      y: (modelData.at[1] - tile.mon.y) * tile.sc
      width: Math.max(tile.small ? 14 : 24, modelData.size[0] * tile.sc)
      height: Math.max(tile.small ? 10 : 18, modelData.size[1] * tile.sc)
      opacity: ov.dragAddr === modelData.address ? 0.3 : 1

      ClippingRectangle {
        anchors.fill: parent
        anchors.margins: 1
        radius: tile.small ? 5 : 7
        color: host.theme.bgBase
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
            implicitSize: Math.min(tile.small ? 22 : 40, wItem.height * 0.45)
            source: host.iconFor(wItem.modelData)
          }
          Text {
            visible: !tile.small
            width: wItem.width - 12
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            text: wItem.modelData.title
            color: host.theme.textSecondary
            font.pixelSize: 10
            font.family: host.font
          }
        }
      }
      IconImage {
        visible: shot.visible && shot.hasContent && wItem.height > 30
        x: 4; y: parent.height - height - 4
        implicitSize: tile.small ? 14 : 18
        source: host.iconFor(wItem.modelData)
      }
      // borda (seleção / hover)
      Rectangle {
        anchors.fill: parent
        radius: 8
        color: "transparent"
        border.width: wItem.selected ? (tile.small ? 2 : 3) : 1
        border.color: wItem.selected ? host.theme.accentPrimary : wArea.containsMouse ? host.theme.textMuted : host.theme.bgBorder
      }

      // Clique = focar a janela; arrastar (> 8 px) = mover/arrumar. Tudo acontece nesta
      // mesma superfície (o outro monitor aparece aqui como faixa pequena), então o
      // Wayland nunca corta o arraste no meio.
      MouseArea {
        id: wArea
        anchors.fill: parent
        hoverEnabled: true
        preventStealing: true
        cursorShape: ov.dragAddr !== "" ? Qt.ClosedHandCursor : Qt.PointingHandCursor
        property point start
        property bool moved: false
        function globalOf(m) { const p = mapToItem(host, m.x, m.y); return Qt.point(host.screenData.x + p.x, host.screenData.y + p.y); }
        onPressed: (m) => { start = Qt.point(m.x, m.y); moved = false; }
        onPositionChanged: (m) => {
          if (!pressed) return;
          const g = globalOf(m);
          if (!moved && Math.abs(m.x - start.x) + Math.abs(m.y - start.y) > 8) { moved = true; ov.startDrag(wItem.modelData, g.x, g.y); }
          if (moved) ov.updateDrag(g.x, g.y);
        }
        onReleased: (m) => {
          if (moved) { const g = globalOf(m); ov.finishDrag(g.x, g.y); }
          else { ov.close(); ov.focusWindow(wItem.modelData.address); }
        }
        onCanceled: ov.cancelDrag()
      }
    }
  }

  // prévia de onde a janela vai ficar
  Rectangle {
    visible: tile.dropHere && host.myTarget.zone !== "none"
    x: visible ? host.myTarget.rect.x : 0
    y: visible ? host.myTarget.rect.y : 0
    width: visible ? host.myTarget.rect.width : 0
    height: visible ? host.myTarget.rect.height : 0
    radius: 8
    color: Qt.rgba(host.theme.accentGreen.r, host.theme.accentGreen.g, host.theme.accentGreen.b, host.myTarget && host.myTarget.zone === "ws" ? 0.10 : 0.28)
    border.width: 2
    border.color: host.theme.accentGreen
    Behavior on x { NumberAnimation { duration: 90 } }
    Behavior on y { NumberAnimation { duration: 90 } }
    Behavior on width { NumberAnimation { duration: 90 } }
    Behavior on height { NumberAnimation { duration: 90 } }
    Text {
      anchors.centerIn: parent
      visible: parent.width > 70
      text: {
        const z = host.myTarget ? host.myTarget.zone : "";
        return z === "swap" ? "󰓡 trocar" : z === "left" ? "\uf060 esquerda" : z === "right" ? "direita \uf061"
             : z === "top" ? "\uf062 em cima" : z === "bottom" ? "\uf063 embaixo" : z === "float" ? "soltar aqui" : "mover pra cá";
      }
      color: host.theme.textPrimary
      font.pixelSize: tile.small ? 10 : 11
      font.bold: true
      font.family: host.font
    }
  }

  // número do workspace
  Rectangle {
    anchors.left: parent.left
    anchors.top: parent.top
    anchors.margins: tile.small ? 5 : 8
    width: tile.small ? 22 : 26; height: tile.small ? 18 : 22; radius: 7
    color: tile.isActive ? host.theme.accentPrimary : Qt.rgba(host.theme.bgBase.r, host.theme.bgBase.g, host.theme.bgBase.b, 0.85)
    Text {
      anchors.centerIn: parent
      text: tile.wsId
      color: tile.isActive ? host.theme.bgBase : host.theme.textPrimary
      font.pixelSize: tile.small ? 10 : 12
      font.bold: true
      font.family: host.font
    }
  }
}
