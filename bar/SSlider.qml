// [cabeçalho] SSlider.qml — Slider com rótulo do menu de personalização (arrastar, clicar ou rolar).
// Usado em: SettingsPanel.qml.

import QtQuick

// Labeled slider: drag, click or mouse wheel. Emits moved(value) (snapped to step).
Item {
  id: sl
  property var theme
  property string font: "JetBrains Mono Nerd Font"
  property string label: ""
  property string valueText: ""
  property real from: 0
  property real to: 1
  property real step: 0.05
  property real value: 0
  property bool enabled2: true
  signal moved(real value)

  height: 38
  opacity: enabled2 ? 1 : 0.45

  function snap(v) {
    const s = Math.round((v - from) / step) * step + from;
    return Math.max(from, Math.min(to, Number(s.toFixed(4))));
  }
  function setFromX(x) {
    const f = Math.max(0, Math.min(1, x / track.width));
    const v = snap(from + f * (to - from));
    if (v !== value) moved(v);
  }

  Text {
    anchors.left: parent.left
    anchors.top: parent.top
    text: sl.label
    color: sl.theme.textSecondary
    font.pixelSize: 11
    font.family: sl.font
  }
  Text {
    anchors.right: parent.right
    anchors.top: parent.top
    text: sl.valueText
    color: sl.theme.textPrimary
    font.pixelSize: 11
    font.bold: true
    font.family: sl.font
  }
  Item {
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.bottom: parent.bottom
    height: 16
    Rectangle {
      id: track
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.leftMargin: 7
      anchors.rightMargin: 7
      anchors.verticalCenter: parent.verticalCenter
      height: 4
      radius: 2
      color: sl.theme.bgSurface
      readonly property real frac: (sl.value - sl.from) / Math.max(0.0001, sl.to - sl.from)
      Rectangle {
        width: parent.width * parent.frac
        height: parent.height
        radius: 2
        color: sl.theme.accentPrimary
      }
      Rectangle {
        x: parent.width * parent.frac - width / 2
        anchors.verticalCenter: parent.verticalCenter
        width: 14; height: 14; radius: 7
        color: drag.pressed || drag.containsMouse ? sl.theme.textPrimary : sl.theme.accentPrimary
        border.width: 2
        border.color: sl.theme.bgBase
      }
    }
    MouseArea {
      id: drag
      anchors.fill: parent
      enabled: sl.enabled2
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      preventStealing: true
      onPressed: (m) => sl.setFromX(m.x - track.x)
      onPositionChanged: (m) => { if (pressed) sl.setFromX(m.x - track.x); }
      onWheel: (w) => {
        const v = sl.snap(sl.value + (w.angleDelta.y > 0 ? sl.step : -sl.step));
        if (v !== sl.value) sl.moved(v);
      }
    }
  }
}
