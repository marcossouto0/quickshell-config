// [cabeçalho] HistoryGraph.qml — Mini gráfico de área (últimas N amostras de 0 a 100).
// Usado em: popups de CPU, RAM e GPU (Bar.qml).

import QtQuick

// Small area chart of the last N samples (0-100).
Rectangle {
  id: graph
  property var theme
  property var values: []
  property int capacity: 30
  property color lineColor: theme.accentPrimary

  height: 56
  radius: 8
  color: theme.bgSurface
  border.width: 1
  border.color: theme.bgBorder

  onValuesChanged: canvas.requestPaint()
  onLineColorChanged: canvas.requestPaint()

  // 50% guide line
  Rectangle {
    x: 1; width: parent.width - 2; height: 1
    y: parent.height / 2
    color: Qt.rgba(graph.theme.bgBorder.r, graph.theme.bgBorder.g, graph.theme.bgBorder.b, 0.6)
  }

  Canvas {
    id: canvas
    anchors.fill: parent
    anchors.margins: 3
    onWidthChanged: requestPaint()
    onPaint: {
      const ctx = getContext("2d");
      ctx.reset();
      const v = graph.values;
      if (!v || v.length < 2) return;
      const n = graph.capacity;
      const step = width / (n - 1);
      const x0 = width - (v.length - 1) * step;
      const yOf = val => height - Math.max(0, Math.min(100, val)) / 100 * height;
      const c = graph.lineColor;

      ctx.beginPath();
      ctx.moveTo(x0, height);
      for (let i = 0; i < v.length; i++) ctx.lineTo(x0 + i * step, yOf(v[i]));
      ctx.lineTo(x0 + (v.length - 1) * step, height);
      ctx.closePath();
      ctx.fillStyle = Qt.rgba(c.r, c.g, c.b, 0.22);
      ctx.fill();

      ctx.beginPath();
      for (let i = 0; i < v.length; i++) {
        const x = x0 + i * step, y = yOf(v[i]);
        if (i === 0) ctx.moveTo(x, y); else ctx.lineTo(x, y);
      }
      ctx.lineWidth = 1.6;
      ctx.strokeStyle = c;
      ctx.stroke();
    }
  }
}
