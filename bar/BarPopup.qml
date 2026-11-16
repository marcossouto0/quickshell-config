import Quickshell
import Quickshell.Hyprland
import QtQuick

// Popup anchored under a bar item. Fades/slides in, closes on click
// outside (Hyprland focus grab) or Escape.
PopupWindow {
  id: popup

  property var theme
  property Item anchorItem
  property var barWindow
  property bool open: false
  property int popupWidth: 280
  property int padding: 14
  default property alias content: inner.data

  signal closeRequested()

  property real shown: open ? 1 : 0
  Behavior on shown { NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }

  visible: shown > 0.001
  color: "transparent"
  implicitWidth: popupWidth
  implicitHeight: box.height

  anchor.item: anchorItem
  anchor.rect.x: 0
  anchor.rect.y: 0
  anchor.rect.width: anchorItem ? anchorItem.width : 1
  anchor.rect.height: anchorItem ? anchorItem.height + 10 : 1
  anchor.edges: Edges.Bottom
  anchor.gravity: Edges.Bottom
  anchor.adjustment: PopupAdjustment.Slide

  HyprlandFocusGrab {
    active: popup.open && popup.visible
    windows: popup.barWindow ? [popup, popup.barWindow] : [popup]
    onCleared: popup.closeRequested()
  }

  Item {
    anchors.fill: parent
    focus: true
    Keys.onEscapePressed: popup.closeRequested()

    Rectangle {
      id: box
      width: popup.popupWidth
      height: inner.implicitHeight + popup.padding * 2
      y: -10 * (1 - popup.shown)
      opacity: popup.shown
      radius: 14
      color: Qt.rgba(popup.theme.bgBase.r, popup.theme.bgBase.g, popup.theme.bgBase.b, 0.96)
      border.width: 1
      border.color: popup.theme.bgBorder

      Column {
        id: inner
        x: popup.padding
        y: popup.padding
        width: popup.popupWidth - popup.padding * 2
        spacing: 10
      }
    }
  }
}
