// [cabeçalho] SToggle.qml — Linha com interruptor (liga/desliga) do menu de personalização.
// Usado em: SettingsPanel.qml.

import QtQuick

// Settings row: [icon] label ........ (switch). Whole row is clickable.
Rectangle {
  id: t
  property var theme
  property string font: "JetBrains Mono Nerd Font"
  property string icon: ""
  property color iconColor: theme.textSecondary
  property string label: ""
  property bool checked: false
  signal toggled(bool value)

  height: 28
  radius: 8
  color: area.containsMouse ? theme.bgHover : "transparent"
  Behavior on color { ColorAnimation { duration: 120 } }

  Text {
    id: ic
    anchors.left: parent.left
    anchors.leftMargin: 6
    anchors.verticalCenter: parent.verticalCenter
    width: t.icon !== "" ? 18 : 0
    horizontalAlignment: Text.AlignHCenter
    text: t.icon
    color: t.checked ? t.iconColor : t.theme.textMuted
    font.pixelSize: 13
    font.family: Config.iconFont
  }
  Text {
    anchors.left: ic.right
    anchors.leftMargin: t.icon !== "" ? 6 : 0
    anchors.right: sw.left
    anchors.rightMargin: 6
    anchors.verticalCenter: parent.verticalCenter
    text: t.label
    color: t.checked ? t.theme.textPrimary : t.theme.textSecondary
    font.pixelSize: 11
    font.family: t.font
    elide: Text.ElideRight
  }
  Rectangle {
    id: sw
    anchors.right: parent.right
    anchors.rightMargin: 6
    anchors.verticalCenter: parent.verticalCenter
    width: 30; height: 16; radius: 8
    color: t.checked ? t.theme.accentPrimary : t.theme.bgSurface
    border.width: 1
    border.color: t.checked ? t.theme.accentPrimary : t.theme.bgBorder
    Behavior on color { ColorAnimation { duration: 140 } }
    Rectangle {
      width: 12; height: 12; radius: 6
      anchors.verticalCenter: parent.verticalCenter
      x: t.checked ? parent.width - width - 2 : 2
      color: t.checked ? t.theme.bgBase : t.theme.textMuted
      Behavior on x { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
    }
  }
  MouseArea {
    id: area
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onClicked: t.toggled(!t.checked)
  }
}
