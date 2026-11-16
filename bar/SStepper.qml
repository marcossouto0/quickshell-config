// [cabeçalho] SStepper.qml — Campo numérico com botões − / + (e rolagem) do menu de personalização.
// Usado em: SettingsPanel.qml.

import QtQuick

// label ........ [-] value [+]   (wheel also changes the value)
Item {
  id: st
  property var theme
  property string font: "JetBrains Mono Nerd Font"
  property string label: ""
  property string suffix: ""
  property int value: 0
  property int from: 0
  property int to: 100
  property int step: 1
  signal changed2(int value)

  height: 28
  function bump(d) {
    const v = Math.max(from, Math.min(to, value + d));
    if (v !== value) changed2(v);
  }

  Text {
    anchors.left: parent.left
    anchors.verticalCenter: parent.verticalCenter
    text: st.label
    color: st.theme.textSecondary
    font.pixelSize: 11
    font.family: st.font
  }
  Row {
    anchors.right: parent.right
    anchors.verticalCenter: parent.verticalCenter
    spacing: 4
    Repeater {
      model: [-1, 0, 1]
      Rectangle {
        required property int modelData
        width: modelData === 0 ? 58 : 24
        height: 24
        radius: 8
        color: modelData === 0 ? "transparent" : (bArea.containsMouse ? st.theme.bgHover : st.theme.bgSurface)
        border.width: modelData === 0 ? 0 : 1
        border.color: st.theme.bgBorder
        Text {
          anchors.centerIn: parent
          text: modelData === 0 ? st.value + st.suffix : (modelData < 0 ? "−" : "+")
          color: st.theme.textPrimary
          font.pixelSize: modelData === 0 ? 12 : 14
          font.bold: modelData === 0
          font.family: st.font
        }
        MouseArea {
          id: bArea
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: modelData === 0 ? Qt.ArrowCursor : Qt.PointingHandCursor
          onClicked: if (modelData !== 0) st.bump(modelData * st.step)
          onWheel: (w) => st.bump((w.angleDelta.y > 0 ? 1 : -1) * st.step)
        }
      }
    }
  }
}
