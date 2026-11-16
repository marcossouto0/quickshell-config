// [cabeçalho] QuickButton.qml — Botão de ícone compacto do grupo rápido (mic, Pomodoro, modo jogo, notificações, layout, ⚙).
// Usado em: Bar.qml.

import QtQuick

// Compact icon button used inside the "quick" pill group
// (mic, pomodoro, game mode, notifications). Optional label and badge.
Rectangle {
  id: btn
  property var theme
  property string font: "JetBrains Mono Nerd Font"
  property string icon: ""
  property string label: ""
  property color iconColor: theme.textPrimary
  property bool active: false
  property int badge: 0
  readonly property bool hovered: area.containsMouse
  signal clicked(var mouse)
  signal wheeled(var wheel)

  readonly property color _accent: theme.accentPrimary
  height: BarSettings.pillHeight - 4
  width: row.implicitWidth + 10
  radius: height / 2
  color: active ? Qt.rgba(_accent.r, _accent.g, _accent.b, 0.25)
       : hovered ? Qt.rgba(_accent.r, _accent.g, _accent.b, 0.12)
       : "transparent"
  Behavior on color { ColorAnimation { duration: 140 } }
  Behavior on width { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

  Row {
    id: row
    anchors.centerIn: parent
    spacing: 4
    Text {
      anchors.verticalCenter: parent.verticalCenter
      text: btn.icon
      color: btn.iconColor
      font.pixelSize: BarSettings.px(14)
      font.family: Config.iconFont
      Behavior on color { ColorAnimation { duration: 140 } }
    }
    Text {
      anchors.verticalCenter: parent.verticalCenter
      visible: btn.label !== ""
      text: btn.label
      color: btn.theme.textPrimary
      font.pixelSize: BarSettings.px(11)
      font.family: btn.font
    }
  }

  // count badge
  Rectangle {
    visible: btn.badge > 0
    anchors.right: parent.right
    anchors.top: parent.top
    anchors.rightMargin: -2
    anchors.topMargin: -3
    height: 12
    width: Math.max(12, badgeText.implicitWidth + 6)
    radius: 6
    color: btn.theme.accentRed
    Text {
      id: badgeText
      anchors.centerIn: parent
      text: btn.badge > 99 ? "99+" : btn.badge
      color: btn.theme.bgBase
      font.pixelSize: BarSettings.px(8)
      font.bold: true
      font.family: btn.font
    }
  }

  MouseArea {
    id: area
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
    onClicked: (m) => btn.clicked(m)
    onWheel: (w) => btn.wheeled(w)
  }
}
