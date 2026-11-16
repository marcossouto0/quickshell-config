// [cabeçalho] Dock.qml — Dock de apps embaixo da tela (pasta dock/ inteira é só dela).
// Fixados + abertos, pontinhos = nº de janelas, destaque = app focado. Esquerdo abre/foca/alterna,
// meio = nova janela, direito = menu (fixar/soltar, fechar janelas). Passe o mouse = nome.
// Auto-ocultar (BarSettings.dockMode): "always" = sempre visível (reserva espaço),
// "auto" = some quando uma janela encosta nela, "hidden" = sempre escondida.
// Escondida, volta quando o mouse encosta na borda de baixo (faixa fina) ou com
// `quickshell ipc call dock toggle`. Liga/desliga: ⚙ → Módulos → Dock. Remover: README → "Dock".

import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Widgets
import QtQuick
import "../bar"

Scope {
  id: root
  property var theme: DefaultTheme {}
  property string font: Config.font

  IpcHandler {
    target: "dock"
    function toggle(): void { DockState.forceShown = !DockState.forceShown; }
    function open(): void { DockState.forceShown = true; }
    function close(): void { DockState.forceShown = false; }
  }

  Variants {
    model: Quickshell.screens.filter(s => BarSettings.dockEnabled
                                     && (BarSettings.dockBothMonitors || s.name === DockState.primaryMonitor
                                         || !Quickshell.screens.some(x => x.name === DockState.primaryMonitor)))

    PanelWindow {
      id: win
      required property var modelData
      screen: modelData
      color: "transparent"

      readonly property int iconSize: BarSettings.dockIconSize
      readonly property int cell: iconSize + 14
      readonly property int margin: 6
      readonly property int dockH: cell + 10
      readonly property var hmon: Hyprland.monitorFor(modelData)

      // ---- auto-ocultar ----
      // janela do workspace ativo deste monitor encostando no retângulo da dock?
      readonly property bool overlapped: {
        if (!hmon || !hmon.activeWorkspace) return false;
        const ws = hmon.activeWorkspace.id;
        const W = modelData.width, H = modelData.height;
        const x0 = (W - dockBg.width) / 2, x1 = x0 + dockBg.width, y0 = H - dockH - margin;
        for (const c of DockState.clients) {
          if (!c.workspace || c.workspace.id !== ws || c.hidden) continue;
          const cx = c.at[0] - hmon.x, cy = c.at[1] - hmon.y;
          if (cx < x1 && cx + c.size[0] > x0 && cy + c.size[1] > y0) return true;
        }
        return false;
      }
      property bool hovering: hover.hovered || DockState.menuOpenCount > 0
      readonly property bool wantShown: BarSettings.dockMode === "always" || DockState.forceShown || hovering
                                        || (BarSettings.dockMode === "auto" && !overlapped)
      property bool shown: wantShown
      onWantShownChanged: if (wantShown) { hideDelay.stop(); shown = true; } else hideDelay.restart()
      Timer { id: hideDelay; interval: 450; onTriggered: win.shown = win.wantShown }
      property real slide: shown ? 0 : 1
      Behavior on slide { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

      exclusionMode: BarSettings.dockMode === "always" ? ExclusionMode.Normal : ExclusionMode.Ignore
      exclusiveZone: BarSettings.dockMode === "always" ? dockH + margin : 0
      WlrLayershell.layer: WlrLayer.Top
      WlrLayershell.namespace: "quickshell-dock"
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
      anchors { bottom: true; left: true; right: true }
      // espaço extra em cima pro nome (tooltip) e o menu de contexto
      implicitHeight: dockH + margin + 150

      // só a dock (ou a faixa de 3 px escondida) pega o mouse; o resto passa pra janela de baixo
      mask: Region { item: win.shown ? inputArea : hotZone }

      Item { id: hotZone; anchors.bottom: parent.bottom; anchors.horizontalCenter: parent.horizontalCenter; width: dockBg.width + 40; height: 3 }
      Item {
        id: inputArea
        x: Math.min(dockBg.x, menu.visible ? menu.x : dockBg.x)
        width: Math.max(dockBg.x + dockBg.width, menu.visible ? menu.x + menu.width : 0) - x
        y: menu.visible ? menu.y : dockBg.y - 4
        height: parent.height - y
      }
      HoverHandler { id: hover }

      // ---- a dock ----
      Rectangle {
        id: dockBg
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height - win.dockH - win.margin + win.slide * (win.dockH + win.margin + 2)
        height: win.dockH
        width: row.implicitWidth + 16
        radius: 14
        color: Qt.rgba(root.theme.bgBase.r, root.theme.bgBase.g, root.theme.bgBase.b, 0.92)
        border.width: 1
        border.color: root.theme.bgBorder
        opacity: 1 - win.slide * 0.6

        Row {
          id: row
          anchors.centerIn: parent
          spacing: 2
          Repeater {
            model: DockState.items
            Item {
              id: cellItem
              required property var modelData
              required property int index
              readonly property var wins: DockState.windowsOf(modelData.appId)
              readonly property bool focused: wins.some(c => c.focusHistoryID === 0)
              readonly property bool firstUnpinned: !modelData.pinned && (index === 0 || DockState.items[index - 1].pinned)
              width: win.cell + (firstUnpinned && index > 0 ? 9 : 0)
              height: win.cell

              // separador entre fixados e abertos
              Rectangle {
                visible: cellItem.firstUnpinned && cellItem.index > 0
                x: 2; width: 1; height: win.cell - 16
                anchors.verticalCenter: parent.verticalCenter
                color: root.theme.bgBorder
              }
              Rectangle {
                id: btn
                anchors.right: parent.right
                width: win.cell; height: win.cell
                radius: 10
                color: cellItem.focused ? Qt.rgba(root.theme.accentPrimary.r, root.theme.accentPrimary.g, root.theme.accentPrimary.b, 0.18)
                     : area.containsMouse ? root.theme.bgSurface : "transparent"
                Behavior on color { ColorAnimation { duration: 120 } }
                IconImage {
                  anchors.centerIn: parent
                  anchors.verticalCenterOffset: -2
                  implicitSize: win.iconSize * (area.pressed ? 0.9 : 1)
                  source: DockState.iconFor(cellItem.modelData.appId, cellItem.modelData.cls)
                  Behavior on implicitSize { NumberAnimation { duration: 80 } }
                }
                // pontinhos: 1 por janela (até 3); focado = mais largo e na cor de destaque
                Row {
                  anchors.horizontalCenter: parent.horizontalCenter
                  anchors.bottom: parent.bottom
                  anchors.bottomMargin: 2
                  spacing: 3
                  Repeater {
                    model: Math.min(3, cellItem.wins.length)
                    Rectangle {
                      width: cellItem.focused ? 8 : 4; height: 4; radius: 2
                      color: cellItem.focused ? root.theme.accentPrimary : root.theme.textSecondary
                    }
                  }
                }
                MouseArea {
                  id: area
                  anchors.fill: parent
                  hoverEnabled: true
                  acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                  cursorShape: Qt.PointingHandCursor
                  onClicked: (m) => {
                    const id = cellItem.modelData.appId;
                    if (m.button === Qt.MiddleButton) DockState.launch(id);
                    else if (m.button === Qt.RightButton) menu.openFor(cellItem, cellItem.modelData, cellItem.wins.length);
                    else { menu.close(); DockState.activate(id); }
                  }
                }
              }
              // nome ao passar o mouse
              Rectangle {
                visible: area.containsMouse && !menu.visible
                anchors.horizontalCenter: btn.horizontalCenter
                y: -height - 8
                width: tip.implicitWidth + 14; height: tip.implicitHeight + 8
                radius: 6
                color: root.theme.bgSurface
                border.width: 1; border.color: root.theme.bgBorder
                Text {
                  id: tip
                  anchors.centerIn: parent
                  text: DockState.nameFor(cellItem.modelData.appId, cellItem.modelData.cls)
                        + (cellItem.wins.length > 1 ? "  (" + cellItem.wins.length + " janelas)" : "")
                  color: root.theme.textPrimary
                  font.pixelSize: 11; font.family: root.font
                }
              }
            }
          }
        }
      }

      // ---- menu de contexto (botão direito) ----
      Rectangle {
        id: menu
        property var app: null
        property int count: 0
        visible: app !== null && win.shown
        onVisibleChanged: DockState.menuOpenCount = Math.max(0, DockState.menuOpenCount + (visible ? 1 : -1))
        function openFor(item, app_, n) {
          app = app_; count = n;
          const p = item.mapToItem(win.contentItem, item.width / 2, 0);
          x = Math.max(4, Math.min(win.width - width - 4, p.x - width / 2));
        }
        function close() { app = null; }
        y: dockBg.y - height - 8
        width: 200
        height: menuCol.implicitHeight + 10
        radius: 10
        color: root.theme.bgBase
        border.width: 1; border.color: root.theme.bgBorder
        Column {
          id: menuCol
          anchors.centerIn: parent
          width: parent.width - 10
          Repeater {
            model: menu.app === null ? [] : [
              { t: DockState.nameFor(menu.app.appId, menu.app.cls), head: true },
              { t: "󰐃  " + (DockState.isPinned(menu.app.appId) ? "Soltar da dock" : "Fixar na dock"), a: "pin" },
              { t: "  Nova janela", a: "new" },
              { t: "󰅖  " + (menu.count > 1 ? "Fechar " + menu.count + " janelas" : "Fechar janela"), a: "close", hide: menu.count === 0 }
            ].filter(o => !o.hide)
            Rectangle {
              required property var modelData
              width: menuCol.width; height: 26; radius: 6
              color: !modelData.head && ma.containsMouse ? root.theme.bgSurface : "transparent"
              Text {
                anchors.verticalCenter: parent.verticalCenter
                x: 8; width: parent.width - 16; elide: Text.ElideRight
                text: modelData.t
                color: modelData.head ? root.theme.textMuted : (modelData.a === "close" ? root.theme.accentRed : root.theme.textPrimary)
                font.pixelSize: 11; font.bold: !!modelData.head; font.family: root.font
              }
              MouseArea {
                id: ma
                anchors.fill: parent
                enabled: !parent.modelData.head
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                  const id = menu.app.appId, a = parent.modelData.a;
                  menu.close();
                  if (a === "pin") DockState.togglePin(id);
                  else if (a === "new") DockState.launch(id);
                  else if (a === "close") DockState.closeAll(id);
                }
              }
            }
          }
        }
      }
      // fecha o menu ao sair com o mouse da dock
      Connections { target: hover; function onHoveredChanged() { if (!hover.hovered) menuClose.restart(); else menuClose.stop(); } }
      Timer { id: menuClose; interval: 700; onTriggered: menu.close() }
    }
  }
}
