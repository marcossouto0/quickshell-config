// [cabeçalho] WallPicker.qml — Seletor de papel de parede (pasta wallpicker/ inteira é só dele).
// Abre com SUPER+SHIFT+P ou `quickshell ipc call wallpicker toggle`. Grade de miniaturas da pasta
// (⚙ → Módulos → Papel de parede; a pasta dá pra trocar no campo do topo), digite pra buscar,
// setas + Enter ou clique aplicam, Esc fecha. Monitor: um botão por tela (nomes lidos do Hyprland) + Ambos; com uma tela só, some. "Tema segue o papel de
// parede" gera as cores da barra pela imagem (theme-switcher/wallpaper-theme). Remover: README.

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
  property string query: ""
  readonly property var shown: WallState.images.filter(p => p.split("/").pop().toLowerCase().indexOf(query.toLowerCase()) >= 0)

  IpcHandler {
    target: "wallpicker"
    function toggle(): void { if (BarSettings.wallpickerEnabled) WallState.open = !WallState.open; }
    function open(): void { if (BarSettings.wallpickerEnabled) WallState.open = true; }
    function close(): void { WallState.open = false; }
  }

  // janela criada só quando precisa (e destruída 5s depois de fechar) — libera RAM/GPU
  LazyHold { id: winHold; when: WallState.open; delay: 5000 }
  LazyLoader {
    active: winHold.active
  PanelWindow {
    id: win
    visible: WallState.open
    screen: Quickshell.screens.find(s => Hyprland.focusedMonitor && s.name === Hyprland.focusedMonitor.name) || Quickshell.screens[0]
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-wallpicker"
    // teclado só enquanto aberto (a janela nem existe fechada)
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    anchors { top: true; bottom: true; left: true; right: true }
    onVisibleChanged: if (visible) { root.query = ""; search.text = ""; grid.currentIndex = 0; search.forceActiveFocus(); }
    Component.onCompleted: if (visible) { root.query = ""; search.text = ""; grid.currentIndex = 0; search.forceActiveFocus(); }

    Rectangle {
      anchors.fill: parent
      color: Qt.rgba(0, 0, 0, 0.35)
      MouseArea { anchors.fill: parent; onClicked: WallState.open = false }
    }

    Rectangle {
      id: card
      anchors.centerIn: parent
      width: Math.min(parent.width - 80, 960)
      height: Math.min(parent.height - 120, 620)
      radius: 16
      color: root.theme.bgBase
      border.width: 1; border.color: root.theme.bgBorder
      MouseArea { anchors.fill: parent }   // cliques dentro não fecham

      Column {
        anchors.fill: parent
        anchors.margins: 16
        spacing: 10

        // ---- topo: título, pasta, monitor, tema ----
        Row {
          width: parent.width
          spacing: 10
          Text { text: "󰸉  Papel de parede"; color: root.theme.textPrimary; font.pixelSize: 15; font.bold: true; font.family: root.font; anchors.verticalCenter: parent.verticalCenter }
          Rectangle {
            width: 280; height: 28; radius: 8
            color: root.theme.bgSurface; border.width: 1; border.color: dirIn.activeFocus ? root.theme.accentPrimary : root.theme.bgBorder
            anchors.verticalCenter: parent.verticalCenter
            Text { id: dirIcon; text: "󰉋"; x: 8; anchors.verticalCenter: parent.verticalCenter; color: root.theme.textMuted; font.family: root.font }
            TextInput {
              id: dirIn
              anchors.left: dirIcon.right; anchors.leftMargin: 6; anchors.right: parent.right; anchors.rightMargin: 8
              anchors.verticalCenter: parent.verticalCenter
              text: BarSettings.wallpaperDir
              clip: true
              color: root.theme.textPrimary; font.pixelSize: 11; font.family: root.font
              onAccepted: { BarSettings.wallpaperDir = text; search.forceActiveFocus(); }
              Keys.onEscapePressed: WallState.open = false
            }
          }
          SSegment {
            width: 230
            anchors.verticalCenter: parent.verticalCenter
            theme: root.theme; font: root.font
            visible: Quickshell.screens.length > 1
            // um botão por monitor: rótulo curto = fabricante (se curto, ex. "TRO") ou 1ª palavra do modelo
            options: Quickshell.screens.map(s => {
                       const m = Hyprland.monitors.values.find(x => x.name === s.name);
                       const o = m ? (m.lastIpcObject || {}) : {};
                       const lbl = o.make && o.make.length <= 4 ? o.make : ((o.model || s.model || s.name).split(" ")[0]);
                       return { value: s.name, label: lbl.substring(0, 8) };
                     }).concat([{ value: "both", label: "Ambos" }])
            current: WallState.target
            onPicked: (v) => BarSettings.wallpaperTarget = v
          }
          SToggle {
            width: Math.max(150, parent.width - x)
            anchors.verticalCenter: parent.verticalCenter
            theme: root.theme; font: root.font
            icon: "󰏘"; iconColor: root.theme.accentOrange
            label: "Tema segue o papel"
            checked: BarSettings.wallpaperFollowTheme
            onToggled: (v) => BarSettings.wallpaperFollowTheme = v
          }
        }

        // ---- busca ----
        Rectangle {
          width: parent.width; height: 32; radius: 8
          color: root.theme.bgSurface; border.width: 1; border.color: search.activeFocus ? root.theme.accentPrimary : root.theme.bgBorder
          Text { id: sIcon; text: ""; x: 10; anchors.verticalCenter: parent.verticalCenter; color: root.theme.textMuted; font.family: root.font }
          TextInput {
            id: search
            anchors.left: sIcon.right; anchors.leftMargin: 8; anchors.right: parent.right; anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            color: root.theme.textPrimary; font.pixelSize: 12; font.family: root.font
            onTextChanged: { root.query = text; grid.currentIndex = 0; }
            Keys.onEscapePressed: WallState.open = false
            Keys.onReturnPressed: if (root.shown.length > 0) WallState.apply(root.shown[grid.currentIndex])
            Keys.onEnterPressed: if (root.shown.length > 0) WallState.apply(root.shown[grid.currentIndex])
            Keys.onLeftPressed: grid.moveCurrentIndexLeft()
            Keys.onRightPressed: grid.moveCurrentIndexRight()
            Keys.onUpPressed: grid.moveCurrentIndexUp()
            Keys.onDownPressed: grid.moveCurrentIndexDown()
            Text {
              visible: parent.text === ""
              text: "Buscar pelo nome…  (setas + Enter aplicam, Esc fecha)"
              color: root.theme.textMuted; font: parent.font
            }
          }
        }

        // ---- grade ----
        GridView {
          id: grid
          width: parent.width
          height: parent.height - y
          clip: true
          cellWidth: Math.floor(width / Math.max(1, Math.floor(width / 230)))
          cellHeight: cellWidth * 9 / 16 + 30
          model: root.shown
          boundsBehavior: Flickable.StopAtBounds
          delegate: Item {
            required property string modelData
            required property int index
            width: grid.cellWidth; height: grid.cellHeight
            readonly property bool isCur: GridView.isCurrentItem
            readonly property var onMons: Object.keys(WallState.active).filter(k => WallState.active[k] === modelData)
            Rectangle {
              anchors.fill: parent; anchors.margins: 5
              radius: 10
              color: parent.isCur || ma.containsMouse ? root.theme.bgSurface : "transparent"
              border.width: parent.isCur ? 2 : 1
              border.color: parent.isCur ? root.theme.accentPrimary : root.theme.bgBorder
              Image {
                id: thumb
                x: 6; y: 6; width: parent.width - 12; height: width * 9 / 16
                source: "file://" + modelData
                sourceSize.width: 320
                fillMode: Image.PreserveAspectCrop
                asynchronous: true; cache: true; smooth: true
              }
              Text {
                anchors.top: thumb.bottom; anchors.topMargin: 3; x: 8; width: parent.width - 16
                elide: Text.ElideMiddle
                text: (onMons.length ? "● " : "") + modelData.split("/").pop()
                color: onMons.length ? root.theme.accentGreen : root.theme.textSecondary
                font.pixelSize: 10; font.family: root.font
              }
              MouseArea {
                id: ma
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: { grid.currentIndex = index; WallState.apply(modelData); }
              }
            }
          }
          Text {
            anchors.centerIn: parent
            visible: root.shown.length === 0
            text: WallState.images.length === 0 ? "Nenhuma imagem em " + BarSettings.wallpaperDir : "Nada encontrado"
            color: root.theme.textMuted; font.pixelSize: 12; font.family: root.font
          }
        }
      }
    }
  }
  }
}
