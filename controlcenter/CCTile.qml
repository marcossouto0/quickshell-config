// [cabeçalho] CCTile.qml — Botão grande de liga/desliga da central de controle (estilo menu rápido do Android).
// Ícone + nome + estado. `checked` pinta com a cor de destaque; `available: false` deixa apagado.
// Usado em: controlcenter/ControlCenter.qml.
import QtQuick
import "../bar"

Rectangle {
  id: t
  property var theme
  property string font: Config.font
  property string icon: ""
  property string label: ""
  property string sub: ""
  property bool checked: false
  property bool available: true
  property color accent: theme.accentPrimary
  signal clicked()

  height: 64
  radius: 16
  opacity: available ? 1 : 0.45
  color: checked ? Qt.rgba(accent.r, accent.g, accent.b, area.containsMouse ? 0.34 : 0.26)
       : area.containsMouse && available ? theme.bgHover : theme.bgSurface
  border.width: 1
  border.color: checked ? Qt.rgba(accent.r, accent.g, accent.b, 0.7) : theme.bgBorder
  Behavior on color { ColorAnimation { duration: 140 } }

  Rectangle {
    id: bubble
    anchors.left: parent.left
    anchors.leftMargin: 10
    anchors.verticalCenter: parent.verticalCenter
    width: 34; height: 34; radius: 17
    color: t.checked ? t.accent : t.theme.bgBase
    Text {
      anchors.centerIn: parent
      text: t.icon
      color: t.checked ? t.theme.bgBase : t.theme.textSecondary
      font.pixelSize: 16
      font.family: Config.iconFont
    }
  }
  Column {
    anchors.left: bubble.right
    anchors.leftMargin: 8
    anchors.right: parent.right
    anchors.rightMargin: 8
    anchors.verticalCenter: parent.verticalCenter
    spacing: 2
    Text {
      width: parent.width
      elide: Text.ElideRight
      text: t.label
      color: t.theme.textPrimary
      font.pixelSize: 12
      font.bold: true
      font.family: t.font
    }
    Text {
      width: parent.width
      elide: Text.ElideRight
      visible: text !== ""
      text: t.sub
      color: t.theme.textMuted
      font.pixelSize: 10
      font.family: t.font
    }
  }
  MouseArea {
    id: area
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: t.available ? Qt.PointingHandCursor : Qt.ArrowCursor
    onClicked: if (t.available) t.clicked()
  }
}
