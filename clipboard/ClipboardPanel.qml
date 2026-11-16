// [cabeçalho] ClipboardPanel.qml — Histórico da área de transferência (pasta clipboard/ é só dele).
// Abre com SUPER+C ou `quickshell ipc call clipboard toggle`. Digite pra buscar; ↑/↓ escolhem;
// Enter cola no app (Shift+Enter só copia); Ctrl+P fixa; Delete apaga; Esc fecha.
// Imagens aparecem como miniatura. Teclado só fica preso enquanto está aberto. Remover: README.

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
  property bool confirmClear: false

  // fixados primeiro, depois o histórico (sem repetir); filtro só no texto
  readonly property var items: {
    const q = query.toLowerCase();
    const pinKeys = ClipState.pins.map(p => ClipState.keyOf(p));
    const all = ClipState.pins.map(p => Object.assign({ pinned: true }, p))
      .concat(ClipState.history.filter(h => pinKeys.indexOf(ClipState.keyOf(h)) < 0).map(h => Object.assign({}, h, { pinned: false })));
    return q === "" ? all : all.filter(e => (e.value || "").toLowerCase().indexOf(q) >= 0);
  }

  IpcHandler {
    target: "clipboard"
    function toggle(): void { if (BarSettings.clipboardEnabled) ClipState.open = !ClipState.open; }
    function open(): void { if (BarSettings.clipboardEnabled) ClipState.open = true; }
    function close(): void { ClipState.open = false; }
  }

  function ago(rec) {
    if (!rec) return "";
    const d = new Date(rec.substring(0, 19).replace(" ", "T"));
    const s = (Date.now() - d.getTime()) / 1000;
    if (isNaN(s)) return "";
    if (s < 60) return "agora";
    if (s < 3600) return Math.floor(s / 60) + " min";
    if (s < 86400) return Math.floor(s / 3600) + " h";
    return Math.floor(s / 86400) + " d";
  }

  // janela criada só quando precisa (e destruída 5s depois de fechar) — libera RAM/GPU
  LazyHold { id: winHold; when: ClipState.open; delay: 5000 }
  LazyLoader {
    active: winHold.active
  PanelWindow {
    id: win
    visible: ClipState.open
    screen: Quickshell.screens.find(s => Hyprland.focusedMonitor && s.name === Hyprland.focusedMonitor.name) || Quickshell.screens[0]
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-clipboard"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    anchors { top: true; bottom: true; left: true; right: true }
    onVisibleChanged: if (visible) { search.text = ""; list.currentIndex = 0; root.confirmClear = false; search.forceActiveFocus(); }
    Component.onCompleted: if (visible) { search.text = ""; list.currentIndex = 0; root.confirmClear = false; search.forceActiveFocus(); }

    MouseArea { anchors.fill: parent; onClicked: ClipState.open = false }

    Rectangle {
      id: card
      anchors.horizontalCenter: parent.horizontalCenter
      y: Math.round(parent.height * 0.12)
      width: 600
      height: Math.min(parent.height * 0.76, 640)
      radius: 16
      color: root.theme.bgBase
      border.width: 1; border.color: root.theme.bgBorder
      MouseArea { anchors.fill: parent }

      Column {
        anchors.fill: parent
        anchors.margins: 14
        spacing: 10

        Item {
          width: parent.width; height: 26
          Text {
            anchors.verticalCenter: parent.verticalCenter
            text: "󰅌  Área de transferência"
            color: root.theme.textPrimary; font.pixelSize: 15; font.bold: true; font.family: root.font
          }
          Rectangle {
            anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
            width: clearTxt.implicitWidth + 18; height: 24; radius: 8
            color: clearMa.containsMouse || root.confirmClear ? Qt.rgba(root.theme.accentRed.r, root.theme.accentRed.g, root.theme.accentRed.b, 0.2) : root.theme.bgSurface
            Text {
              id: clearTxt; anchors.centerIn: parent
              text: root.confirmClear ? "󰆴  Confirmar?" : "󰆴  Limpar tudo"
              color: root.theme.accentRed; font.pixelSize: 11; font.family: root.font
            }
            MouseArea {
              id: clearMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
              onClicked: { if (root.confirmClear) { ClipState.clearAll(); root.confirmClear = false; } else root.confirmClear = true; }
            }
          }
        }

        Rectangle {
          width: parent.width; height: 32; radius: 8
          color: root.theme.bgSurface; border.width: 1; border.color: search.activeFocus ? root.theme.accentPrimary : root.theme.bgBorder
          Text { id: sIcon; text: ""; x: 10; anchors.verticalCenter: parent.verticalCenter; color: root.theme.textMuted; font.family: root.font }
          TextInput {
            id: search
            anchors.left: sIcon.right; anchors.leftMargin: 8; anchors.right: parent.right; anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            color: root.theme.textPrimary; font.pixelSize: 12; font.family: root.font
            onTextChanged: { root.query = text; list.currentIndex = 0; }
            function cur() { return root.items[list.currentIndex]; }
            Keys.onPressed: (ev) => {
              const e = cur();
              if (ev.key === Qt.Key_Escape) { ClipState.open = false; ev.accepted = true; }
              else if (ev.key === Qt.Key_Down) { list.incrementCurrentIndex(); ev.accepted = true; }
              else if (ev.key === Qt.Key_Up) { list.decrementCurrentIndex(); ev.accepted = true; }
              else if ((ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter) && e) {
                if (ev.modifiers & Qt.ShiftModifier) { ClipState.copy(e); ClipState.open = false; } else ClipState.paste(e);
                ev.accepted = true;
              }
              else if (ev.key === Qt.Key_P && (ev.modifiers & Qt.ControlModifier) && e) { ClipState.togglePin(e); ev.accepted = true; }
              else if (ev.key === Qt.Key_Delete && e) { ClipState.remove(e); ev.accepted = true; }
            }
            Text {
              visible: parent.text === ""
              text: "Buscar…  Enter cola · Shift+Enter copia · Ctrl+P fixa · Del apaga"
              color: root.theme.textMuted; font: parent.font
            }
          }
        }

        ListView {
          id: list
          width: parent.width
          height: parent.height - y
          clip: true
          spacing: 4
          model: root.items
          boundsBehavior: Flickable.StopAtBounds
          highlightMoveDuration: 0
          delegate: Rectangle {
            id: row
            required property var modelData
            required property int index
            readonly property bool img: ClipState.isImage(modelData)
            readonly property bool cur: ListView.isCurrentItem
            width: list.width
            height: img ? 84 : Math.min(txt.implicitHeight, 34) + 18
            radius: 10
            color: cur ? root.theme.bgSurface : (rowMa.containsMouse ? Qt.rgba(root.theme.bgSurface.r, root.theme.bgSurface.g, root.theme.bgSurface.b, 0.5) : "transparent")
            border.width: cur ? 1 : 0; border.color: root.theme.accentPrimary

            MouseArea {
              id: rowMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
              onClicked: ClipState.paste(row.modelData)
            }
            Text {
              id: kind
              x: 10; anchors.verticalCenter: parent.verticalCenter
              text: row.modelData.pinned ? "󰐃" : (row.img ? "󰋩" : "󰦨")
              color: row.modelData.pinned ? root.theme.accentOrange : root.theme.textMuted
              font.pixelSize: 13; font.family: root.font
            }
            Image {
              visible: row.img
              x: 32; y: 8; height: parent.height - 16; width: Math.min(220, parent.width - 130)
              source: row.img ? "file://" + row.modelData.filePath : ""
              sourceSize.height: 140
              fillMode: Image.PreserveAspectFit; horizontalAlignment: Image.AlignLeft
              asynchronous: true
            }
            Text {
              id: txt
              visible: !row.img
              x: 32; width: parent.width - 32 - 96
              anchors.verticalCenter: parent.verticalCenter
              text: (row.modelData.value || "").replace(/\s+/g, " ").substring(0, 300)
              wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight
              color: root.theme.textPrimary; font.pixelSize: 12; font.family: root.font
            }
            Row {
              anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter
              spacing: 2
              Text {
                anchors.verticalCenter: parent.verticalCenter
                text: root.ago(row.modelData.recorded)
                color: root.theme.textMuted; font.pixelSize: 10; font.family: root.font
                width: 38; horizontalAlignment: Text.AlignRight; rightPadding: 6
              }
              Repeater {
                model: [
                  { ic: row.modelData.pinned ? "󰐃" : "󰤱", tip: "pin", col: root.theme.accentOrange },
                  { ic: "󰆴", tip: "del", col: root.theme.accentRed }
                ]
                Rectangle {
                  required property var modelData
                  width: 24; height: 24; radius: 6
                  visible: row.cur || rowMa.containsMouse || bMa.containsMouse || (modelData.tip === "pin" && row.modelData.pinned)
                  color: bMa.containsMouse ? root.theme.bgBase : "transparent"
                  Text { anchors.centerIn: parent; text: parent.modelData.ic; color: parent.modelData.col; font.pixelSize: 13; font.family: root.font }
                  MouseArea {
                    id: bMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: parent.modelData.tip === "pin" ? ClipState.togglePin(row.modelData) : ClipState.remove(row.modelData)
                  }
                }
              }
            }
          }
          Text {
            anchors.centerIn: parent
            visible: root.items.length === 0
            text: ClipState.history.length === 0 ? "Histórico vazio (o clipse está rodando?)" : "Nada encontrado"
            color: root.theme.textMuted; font.pixelSize: 12; font.family: root.font
          }
        }
      }
    }
  }
  }
}
