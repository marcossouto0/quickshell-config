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
  property string desc: ""          // descrição curta embaixo do nome (opcional)
  property bool checked: false
  signal toggled(bool value)

  height: Math.max(28, txt.implicitHeight + 10)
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
  // nome + descrição opcional; quebram linha (nada de "..."), o interruptor fica com largura fixa à direita
  Column {
    id: txt
    anchors.left: ic.right
    anchors.leftMargin: t.icon !== "" ? 8 : 0
    anchors.right: sw.left
    anchors.rightMargin: 10
    anchors.verticalCenter: parent.verticalCenter
    spacing: 1
    Text {
      width: parent.width
      text: t.label
      wrapMode: Text.WordWrap
      color: t.checked ? t.theme.textPrimary : t.theme.textSecondary
      font.pixelSize: 11
      font.bold: t.desc !== ""
      font.family: t.font
    }
    Text {
      width: parent.width
      visible: t.desc !== ""
      text: t.desc
      wrapMode: Text.WordWrap
      color: t.theme.textMuted
      font.pixelSize: 10
      font.family: t.font
    }
  }
  Rectangle {
    id: sw
    anchors.right: parent.right
    anchors.rightMargin: 6
    anchors.verticalCenter: parent.verticalCenter
    width: 30; height: 16; radius: 8   // largura fixa: o texto fica com o resto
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
