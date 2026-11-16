import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick
import "../bar"

// Popup rápido (~0,8 s) mostrando o layout de teclado ao trocar (ex.: "BR").
// Substitui o antigo ~/.config/hypr/scripts/hypr_layout_watch.sh (notify-send).
// Trocas seguidas só atualizam o mesmo popup (nunca empilha), não pega foco,
// não recebe cliques e não vai pro histórico de notificações.
// Liga/desliga: menu de personalização da barra → "OSD de layout" (BarSettings.layoutOsd).
// Depende de: bar/KeyboardLayout.qml, bar/BarSettings.qml. Usado em: shell.qml.
Scope {
  id: root
  property var theme: DefaultTheme {}
  property string font: "JetBrains Mono Nerd Font"
  property bool shown: false

  Connections {
    target: KeyboardLayout
    function onLayoutChanged(name) {
      if (!BarSettings.layoutOsd) return;
      root.shown = true;
      hideTimer.restart();
    }
  }

  Timer {
    id: hideTimer
    interval: 800
    onTriggered: root.shown = false
  }

  Variants {
    model: Quickshell.screens

    // janela criada só quando precisa (e destruída 10s depois de fechar) — libera RAM/GPU
    Scope {
      id: slot
      required property var modelData
      LazyHold { id: winHold; when: (!Hyprland.focusedMonitor || Hyprland.focusedMonitor.name === slot.modelData.name) && root.shown; delay: 10000 }
      LazyLoader {
        active: winHold.active
    PanelWindow {
      id: win
      readonly property var modelData: slot.modelData
      property bool qsReady: false
      Component.onCompleted: qsReady = true
      screen: modelData
      // só no monitor focado
      readonly property bool onFocused: !Hyprland.focusedMonitor || Hyprland.focusedMonitor.name === modelData.name
      visible: onFocused && (root.shown || card.opacity > 0.01)
      focusable: false
      color: "transparent"
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
      WlrLayershell.namespace: "quickshell-osd-layout"
      exclusionMode: ExclusionMode.Ignore
      mask: Region {}
      anchors { bottom: true }
      margins.bottom: 110
      // a janela acompanha o cartão (nomes longos como "Portuguese (Brazil)" não cortam)
      implicitWidth: Math.min(card.width + 24, modelData.width - 40)
      implicitHeight: 76

      Rectangle {
        id: card
        anchors.centerIn: parent
        width: row.implicitWidth + 40
        height: 64
        radius: 18
        color: Qt.rgba(root.theme.bgBase.r, root.theme.bgBase.g, root.theme.bgBase.b, 0.94)
        border.width: 1
        border.color: root.theme.bgBorder
        opacity: root.shown && win.qsReady ? 1 : 0
        scale: root.shown && win.qsReady ? 1 : 0.92
        Behavior on opacity { NumberAnimation { duration: 140 } }
        Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

        Row {
          id: row
          anchors.centerIn: parent
          spacing: 14
          Text {
            anchors.verticalCenter: parent.verticalCenter
            text: "\uf11c"
            color: root.theme.accentCyan
            font.pixelSize: 24
            font.family: "JetBrainsMono Nerd Font Propo"
          }
          Text {
            anchors.verticalCenter: parent.verticalCenter
            text: KeyboardLayout.shortName
            color: root.theme.textPrimary
            font.pixelSize: 26
            font.bold: true
            font.family: root.font
          }
          Text {
            anchors.verticalCenter: parent.verticalCenter
            text: KeyboardLayout.name
            color: root.theme.textSecondary
            font.pixelSize: 12
            font.family: root.font
          }
        }
      }
    }
      }
    }
  }
}
