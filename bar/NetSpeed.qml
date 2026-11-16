pragma Singleton

// [cabeçalho] NetSpeed.qml — Velocidade da rede (download/upload) da interface ativa.
// Lê /proc/net/route (qual interface tem a rota padrão) e /proc/net/dev (bytes recebidos/enviados)
// a cada Config.netSpeedInterval. Sem processos externos. Guarda as últimas 60 amostras pro gráfico.
// Só roda quando a pílula mostra a velocidade (BarSettings.netShowDown/netShowUp) ou o popup de rede está aberto
// (contador `popupRefs`). Usado em: Bar.qml (pílula e popup de rede).

import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
  id: root

  property string iface: ""          // ex.: enp3s0 (vazio = sem rota padrão)
  property real down: 0               // bytes/s recebidos
  property real up: 0                 // bytes/s enviados
  property real rxTotal: 0            // bytes recebidos desde o boot (contador do kernel)
  property real txTotal: 0            // bytes enviados desde o boot
  property var downHist: []           // últimas `histSize` amostras (bytes/s)
  property var upHist: []
  readonly property int histSize: 60
  property int popupRefs: 0           // popups de rede abertos (aumenta a precisão do gráfico só quando visível)

  readonly property bool running: (BarSettings.showNetwork && (BarSettings.netShowDown || BarSettings.netShowUp)) || popupRefs > 0

  // estado interno da última leitura
  property real _lastRx: -1
  property real _lastTx: -1
  property real _lastT: 0
  property string _lastIface: ""

  // "1.2 MB/s", "80 KB/s", "0 KB/s"
  function fmtRate(b) { return fmtBytes(b) + "/s"; }
  // versão curta pra barra: "1.2M", "80K", "0K"
  function fmtShort(b) {
    const u = ["K", "M", "G", "T"];
    let i = 0; b /= 1024;
    while (b >= 1000 && i < u.length - 1) { b /= 1024; i++; }
    return (b < 1 ? "0" : b < 10 ? b.toFixed(1) : Math.round(b)) + u[i];
  }
  function fmtBytes(b) {
    const u = ["B", "KB", "MB", "GB", "TB"];
    let i = 0;
    while (b >= 1000 && i < u.length - 1) { b /= 1024; i++; }
    if (i === 0) return (b < 1 ? "0" : Math.round(b)) + " B";
    return (b < 10 ? b.toFixed(1) : Math.round(b)) + " " + u[i];
  }

  Timer {
    interval: Config.netSpeedInterval
    running: root.running
    repeat: true
    triggeredOnStart: true
    onTriggered: { routeFile.reload(); devFile.reload(); }
  }
  onRunningChanged: if (!running) { _lastRx = -1; _lastTx = -1; }

  // rota padrão (destino 00000000) -> interface ativa
  FileView {
    id: routeFile
    path: "/proc/net/route"
    onLoaded: {
      const lines = text().split("\n");
      let found = "";
      for (let i = 1; i < lines.length; i++) {
        const f = lines[i].trim().split(/\s+/);
        if (f.length > 2 && f[1] === "00000000") { found = f[0]; break; }
      }
      root.iface = found;
    }
  }

  FileView {
    id: devFile
    path: "/proc/net/dev"
    onLoaded: {
      if (root.iface === "") { root.down = 0; root.up = 0; return; }
      const m = text().match(new RegExp("^\\s*" + root.iface + ":\\s*(.*)$", "m"));
      if (!m) return;
      const f = m[1].trim().split(/\s+/).map(Number);
      const rx = f[0], tx = f[8];
      const now = Date.now();
      root.rxTotal = rx; root.txTotal = tx;
      if (root._lastRx >= 0 && root._lastIface === root.iface && now > root._lastT) {
        const dt = (now - root._lastT) / 1000;
        root.down = Math.max(0, (rx - root._lastRx) / dt);
        root.up = Math.max(0, (tx - root._lastTx) / dt);
        root.downHist = root.downHist.concat([root.down]).slice(-root.histSize);
        root.upHist = root.upHist.concat([root.up]).slice(-root.histSize);
      }
      root._lastRx = rx; root._lastTx = tx; root._lastT = now; root._lastIface = root.iface;
    }
  }
}
