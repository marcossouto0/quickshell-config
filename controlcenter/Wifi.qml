// [cabeçalho] Wifi.qml — Wi-Fi via nmcli pra central de controle (lista, ligar/desligar, conectar).
// Só consulta enquanto a central está aberta (`active`). Roda o nmcli com LC_ALL=C pra
// ler "enabled/missing" sem tradução. Sem placa Wi-Fi: `hardware` fica false e a central
// mostra só a rede cabeada.
// Usado em: controlcenter/ControlCenter.qml.
import Quickshell
import Quickshell.Io
import QtQuick
import "../bar"

Item {
  id: w
  property bool active: false
  property bool hardware: false
  property bool enabled: false
  property var networks: []          // [{ ssid, signal, secure, inUse, known }]
  property var known: []             // nomes de conexões Wi-Fi salvas
  property string busySsid: ""
  property string error: ""

  function nm(args) { return ["env", "LC_ALL=C", "nmcli"].concat(args); }
  // nmcli -t escapa ":" como "\:"
  function splitT(line) {
    const out = []; let cur = "";
    for (let i = 0; i < line.length; i++) {
      const ch = line[i];
      if (ch === "\\" && i + 1 < line.length) { cur += line[++i]; continue; }
      if (ch === ":") { out.push(cur); cur = ""; continue; }
      cur += ch;
    }
    out.push(cur);
    return out;
  }
  function refresh() { if (!radioProc.running) radioProc.running = true; }
  function setEnabled(on) { toggleProc.command = nm(["radio", "wifi", on ? "on" : "off"]); toggleProc.running = true; }
  // rede salva: sobe a conexão; nova: conecta (com senha, se tiver)
  function connect(ssid, password) {
    error = ""; busySsid = ssid;
    if (known.indexOf(ssid) >= 0 && !password) connProc.command = nm(["connection", "up", "id", ssid]);
    else if (password) connProc.command = nm(["device", "wifi", "connect", ssid, "password", password]);
    else connProc.command = nm(["device", "wifi", "connect", ssid]);
    connProc.running = true;
  }
  function disconnect(ssid) { connProc.command = nm(["connection", "down", "id", ssid]); busySsid = ssid; connProc.running = true; }

  onActiveChanged: if (active) refresh()
  Timer { interval: Config.wifiInterval; repeat: true; running: w.active && w.hardware; onTriggered: w.refresh() }

  Process {
    id: radioProc
    command: w.nm(["-t", "-f", "WIFI-HW,WIFI", "radio"])
    stdout: StdioCollector {
      onStreamFinished: {
        const f = w.splitT(text.trim());
        w.hardware = f[0] === "enabled";
        w.enabled = w.hardware && f[1] === "enabled";
        if (w.enabled) { knownProc.running = true; }
        else w.networks = [];
      }
    }
  }
  Process {
    id: knownProc
    command: w.nm(["-t", "-f", "NAME,TYPE", "connection", "show"])
    stdout: StdioCollector {
      onStreamFinished: {
        w.known = text.trim().split("\n").map(l => w.splitT(l)).filter(f => f[1] === "802-11-wireless").map(f => f[0]);
        listProc.running = true;
      }
    }
  }
  Process {
    id: listProc
    command: w.nm(["-t", "-f", "IN-USE,SSID,SIGNAL,SECURITY", "device", "wifi", "list"])
    stdout: StdioCollector {
      onStreamFinished: {
        const seen = {};
        const list = [];
        for (const l of text.trim().split("\n")) {
          if (!l) continue;
          const f = w.splitT(l);
          const ssid = f[1];
          if (!ssid || seen[ssid]) continue;
          seen[ssid] = true;
          list.push({ ssid: ssid, inUse: f[0] === "*", signal: parseInt(f[2]) || 0,
                      secure: f[3] !== "" && f[3] !== "--", known: w.known.indexOf(ssid) >= 0 });
        }
        list.sort((a, b) => (b.inUse - a.inUse) || (b.signal - a.signal));
        w.networks = list.slice(0, 12);
      }
    }
  }
  Process { id: toggleProc; onExited: w.refresh() }
  Process {
    id: connProc
    stderr: StdioCollector { id: connErr }
    onExited: (code) => {
      if (code !== 0) w.error = (connErr.text || "Falha ao conectar").trim().split("\n").pop();
      w.busySsid = "";
      w.refresh();
    }
  }
}
