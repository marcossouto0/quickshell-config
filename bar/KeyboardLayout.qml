pragma Singleton

import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import QtQuick

// Layout de teclado atual (Hyprland). Lê o layout inicial com `hyprctl devices -j`
// (teclado "main") e depois só escuta o evento `activelayout` do Hyprland — sem polling.
// O Hyprland emite esse evento uma vez por dispositivo de teclado (e o
// hyprland-per-window-layout troca o layout ao mudar de janela), então só
// avisamos (`layoutChanged`) quando o nome realmente muda.
// Usado por: bar/Bar.qml (indicador) e osd/LayoutOSD.qml (popup rápido).
Singleton {
  id: root

  property string name: ""            // ex.: "Portuguese (Brazil)"
  readonly property string shortName: abbrev(name)   // ex.: "BR"
  signal layoutChanged(string name)

  function abbrev(n) {
    if (!n) return "";
    const known = { "English (US)": "US", "Portuguese (Brazil)": "BR", "English (UK)": "UK", "Portuguese": "PT", "Spanish": "ES" };
    if (known[n]) return known[n];
    const m = n.match(/\(([A-Za-z]{2,3})\)/);
    if (m) return m[1].toUpperCase();
    return n.substring(0, 2).toUpperCase();
  }
  function setName(n) {
    n = (n || "").trim();
    if (n === "" || n === root.name) return;
    root.name = n;
    root.layoutChanged(n);
  }
  // troca para o próximo layout (mesmo comando do bind SUPER+CTRL+K)
  function next() { Quickshell.execDetached(["hyprctl", "switchxkblayout", "current", "next"]); }

  Connections {
    target: Hyprland
    function onRawEvent(event) {
      if (event.name !== "activelayout") return;
      // data = "<teclado>,<nome do layout>"
      const d = event.data, i = d.indexOf(",");
      if (i >= 0) root.setName(d.substring(i + 1));
    }
  }

  Process {
    running: true
    command: ["hyprctl", "devices", "-j"]
    stdout: StdioCollector {
      onStreamFinished: {
        try {
          const kbs = JSON.parse(text).keyboards || [];
          const main = kbs.find(k => k.main) || kbs[0];
          // valor inicial: define sem emitir o sinal (não mostra o OSD ao recarregar)
          if (main && root.name === "") root.name = main.active_keymap;
        } catch (e) {}
      }
    }
  }
}
