// [cabeçalho] SSegment.qml — Escolha segmentada (abas/opções) do menu de personalização.
// Usado em: SettingsPanel.qml.

import QtQuick

// Segmented choice: options = [{ value, label }], emits picked(value).
Rectangle {
  id: seg
  property var theme
  property string font: "JetBrains Mono Nerd Font"
  property var options: []
  property var current
  property bool enabled2: true
  signal picked(var value)

  height: 26
  radius: 8
  color: theme.bgSurface
  border.width: 1
  border.color: theme.bgBorder
  opacity: enabled2 ? 1 : 0.45

  Row {
    anchors.fill: parent
    anchors.margins: 2
    Repeater {
      model: seg.options
      Rectangle {
        required property var modelData
        readonly property bool sel: seg.current === modelData.value
        width: (seg.width - 4) / Math.max(1, seg.options.length)
        height: parent.height
        radius: 6
        color: sel ? Qt.rgba(seg.theme.accentPrimary.r, seg.theme.accentPrimary.g, seg.theme.accentPrimary.b, 0.28)
             : segArea.containsMouse ? seg.theme.bgHover : "transparent"
        Behavior on color { ColorAnimation { duration: 120 } }
        Text {
          anchors.centerIn: parent
          width: parent.width - 6
          horizontalAlignment: Text.AlignHCenter
          elide: Text.ElideRight
          text: modelData.label
          color: sel ? seg.theme.textPrimary : seg.theme.textSecondary
          font.pixelSize: 11
          font.bold: sel
          font.family: seg.font
        }
        MouseArea {
          id: segArea
          anchors.fill: parent
          hoverEnabled: true
          enabled: seg.enabled2
          cursorShape: Qt.PointingHandCursor
          onClicked: seg.picked(modelData.value)
        }
      }
    }
  }
}
