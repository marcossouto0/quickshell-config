// [cabeçalho] InfoRow.qml — Linha "rótulo ....... valor" dos popups.
// Usado em: Bar.qml.

import QtQuick

// "label ............ value" row used in popups.
Item {
  id: row
  property var theme
  property string font: "JetBrains Mono Nerd Font"
  property string label: ""
  property string value: ""
  property color valueColor: theme.textPrimary
  width: parent ? parent.width : 200
  height: 16

  Text {
    text: row.label
    color: row.theme.textMuted
    font.pixelSize: 10
    font.family: row.font
    anchors.verticalCenter: parent.verticalCenter
  }
  Text {
    anchors.right: parent.right
    anchors.verticalCenter: parent.verticalCenter
    width: parent.width - 90
    horizontalAlignment: Text.AlignRight
    elide: Text.ElideLeft
    text: row.value
    color: row.valueColor
    font.pixelSize: 10
    font.family: row.font
  }
}
