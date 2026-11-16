// [cabeçalho] Pill.qml — Pílula arredondada usada por todos os módulos da barra (borda, hover, animação).
// Altura vem de BarSettings.pillHeight. Usado em: Bar.qml.

import QtQuick

// Rounded "pill" used by every bar module: 1px border, hover highlight,
// smooth color/width transitions.
Rectangle {
  id: pill

  property var theme
  property bool interactive: true
  property bool active: false
  property int hPadding: 7
  property alias spacing: row.spacing
  readonly property bool hovered: mouse.containsMouse
  default property alias content: row.data

  signal clicked(var mouse)
  signal wheeled(var wheel)

  readonly property color _accent: theme.accentPrimary
  readonly property bool _lit: active || (interactive && hovered)

  height: BarSettings.pillHeight
  width: row.implicitWidth + hPadding * 2
  radius: height / 2
  color: active ? Qt.tint(theme.bgSurface, Qt.rgba(_accent.r, _accent.g, _accent.b, 0.22))
       : _lit ? Qt.tint(theme.bgSurface, Qt.rgba(_accent.r, _accent.g, _accent.b, 0.10))
       : theme.bgSurface
  border.width: 1
  border.color: _lit ? Qt.tint(theme.bgBorder, Qt.rgba(_accent.r, _accent.g, _accent.b, 0.55)) : theme.bgBorder

  Behavior on color { ColorAnimation { duration: 140 } }
  Behavior on border.color { ColorAnimation { duration: 140 } }
  Behavior on width { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

  Row {
    id: row
    anchors.centerIn: parent
    spacing: 6
  }

  MouseArea {
    id: mouse
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: pill.interactive ? Qt.PointingHandCursor : Qt.ArrowCursor
    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
    onClicked: (m) => pill.clicked(m)
    onWheel: (w) => pill.wheeled(w)
  }
}
