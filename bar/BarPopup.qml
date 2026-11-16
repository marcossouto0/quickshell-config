// [cabeçalho] BarPopup.qml — Cartão de popup posicionado embaixo (ou em cima, se a barra estiver na base) da pílula `anchorItem`.
// Não pega foco de teclado. Depende de: BarSettings. Usado em: Bar.qml.

import QtQuick

// Popup card shown inside the bar's overlay window, positioned under its
// anchor pill. Fades/slides in. Clicks inside are handled normally; the
// overlay's backdrop (outside the card) closes it.
Item {
  id: popup

  property var theme
  property Item anchorItem
  property var barWindow
  property bool open: false
  property int popupWidth: 280
  property int padding: 14
  // distance from the screen edge the bar sits on (top or bottom)
  property int topOffset: (barWindow ? barWindow.implicitHeight : 40) + 4
  default property alias content: inner.data

  signal closeRequested()

  // a camada dos popups é criada na hora de abrir: só anima depois de pronta e avisa os
  // handlers de onOpenChanged (que não disparam quando o popup já nasce aberto)
  property bool ready: false
  property real shown: open && ready ? 1 : 0
  Component.onCompleted: { ready = true; if (open) openChanged(); }
  Behavior on shown { NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }

  // horizontal position: centered under the anchor, clamped to the screen
  property real anchorX: 0
  function updatePosition() {
    if (!anchorItem || !parent) return;
    const p = anchorItem.mapToItem(null, anchorItem.width / 2, 0);
    anchorX = p.x;
  }
  onOpenChanged: if (open) updatePosition()

  visible: shown > 0.001
  width: popupWidth
  height: box.height
  x: Math.max(8, Math.min((parent ? parent.width : 1920) - width - 8, anchorX - width / 2))
  y: BarSettings.atBottom ? (parent ? parent.height : 1080) - topOffset - height + 10 * (1 - shown)
                          : topOffset - 10 * (1 - shown)
  opacity: shown

  Rectangle {
    id: box
    width: popup.popupWidth
    height: inner.implicitHeight + popup.padding * 2
    radius: 14
    color: Qt.rgba(popup.theme.bgBase.r, popup.theme.bgBase.g, popup.theme.bgBase.b, 0.96)
    border.width: 1
    border.color: popup.theme.bgBorder

    // swallow clicks/wheel inside the card so they never reach the backdrop
    MouseArea {
      anchors.fill: parent
      acceptedButtons: Qt.AllButtons
      onWheel: (wheel) => wheel.accepted = true
    }

    Column {
      id: inner
      x: popup.padding
      y: popup.padding
      width: popup.popupWidth - popup.padding * 2
      spacing: 10
    }
  }
}
