// [cabeçalho] BarButton.qml — Botão de texto pequeno usado dentro dos popups.
// Usado em: Bar.qml, SettingsPanel.qml.

import QtQuick

// Small text button for popups.
Rectangle {
  id: btn
  property var theme
  property string font: "JetBrains Mono Nerd Font"
  property alias text: label.text
  property bool highlighted: false
  signal clicked()

  readonly property color _accent: theme.accentPrimary
  implicitWidth: label.implicitWidth + 16
  implicitHeight: 24
  radius: 8
  color: highlighted ? Qt.tint(theme.bgSurface, Qt.rgba(_accent.r, _accent.g, _accent.b, 0.25))
       : area.containsMouse ? Qt.tint(theme.bgSurface, Qt.rgba(_accent.r, _accent.g, _accent.b, 0.12))
       : theme.bgSurface
  border.width: 1
  border.color: area.containsMouse ? Qt.tint(theme.bgBorder, Qt.rgba(_accent.r, _accent.g, _accent.b, 0.55)) : theme.bgBorder
  Behavior on color { ColorAnimation { duration: 120 } }

  Text {
    id: label
    anchors.centerIn: parent
    color: btn.theme.textPrimary
    font.pixelSize: 11
    font.family: btn.font
  }

  MouseArea {
    id: area
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onClicked: btn.clicked()
  }
}
