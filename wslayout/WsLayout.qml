pragma Singleton

// [cabeçalho] WsLayout.qml — Layout das janelas (tiling) de cada workspace no Hyprland.
// No Hyprland 0.57 o layout é POR WORKSPACE (workspace rule `layout = ...`); o padrão de todos é
// general.layout = "dwindle" (hypr/config/options.lua). SUPER+TAB / SUPER+SHIFT+TAB trocam
// (hypr/config/binds.lua) e mandam o evento `custom>>wslayout>>nome`, que este arquivo escuta.
// O Hyprland não avisa sozinho quando o layout muda, então relemos `hyprctl workspaces -j`
// nos eventos de workspace/monitor/janela (sem polling).
// Atenção: `hyprctl reload` volta todos os workspaces para o layout padrão.
// Usado em: bar/Bar.qml (indicador + menu) e wslayout/WsLayoutOSD.qml (popup rápido).
// Pra remover tudo: veja o README (seção "Layout das janelas").

import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import QtQuick

Singleton {
  id: root

  // ordem do ciclo (igual à lista do SUPER+TAB no binds.lua)
  readonly property var order: ["scrolling", "dwindle", "master", "monocle"]
  // nome em português, nome curto (barra), ícone (Nerd Font) e descrição (menu)
  readonly property var info: ({
    "dwindle":   { name: "Espiral",    short: "ESP", icon: "󰕴", desc: "Divide a tela ao meio a cada janela nova" },
    "master":    { name: "Mestre",     short: "MES", icon: "󰕮", desc: "Uma janela grande + as outras empilhadas" },
    "scrolling": { name: "Rolagem",    short: "ROL", icon: "󰕭", desc: "Colunas lado a lado, rola na horizontal" },
    "monocle":   { name: "Tela única", short: "UMA", icon: "󰖯", desc: "Uma janela por vez ocupando tudo" }
  })
  function nameOf(l)  { return info[l] ? info[l].name : (l || ""); }
  function shortOf(l) { return info[l] ? info[l].short : (l || "").substring(0, 3).toUpperCase(); }
  function iconOf(l)  { return info[l] ? info[l].icon : "󰕮"; }

  property var byWs: ({})              // { "1": "dwindle", "2": "monocle", ... }
  property int focusedWs: -1           // workspace ativo do monitor focado
  property string focused: ""          // layout dele (ex.: "dwindle")
  // reason: "switch" = trocou o layout; "workspace" = foi pra um workspace com outro layout
  signal layoutChanged(string layout, string reason)

  // workspace ativo de um monitor (pela barra de cada tela)
  function wsOfMonitor(monName) {
    const m = Hyprland.monitors.values.find(x => x.name === monName);
    return m && m.activeWorkspace ? m.activeWorkspace.id : focusedWs;
  }
  function layoutOfMonitor(monName) { return byWs[String(wsOfMonitor(monName))] || focused; }

  // aplica um layout num workspace (padrão: o focado) — mesmo efeito do SUPER+TAB
  function set(layout, wsId) {
    const id = (wsId === undefined || wsId < 0) ? focusedWs : wsId;
    if (id < 0 || !layout) return;
    Quickshell.execDetached(["hyprctl", "eval",
      'hl.workspace_rule({ workspace = "' + id + '", layout = "' + layout + '" }); '
      + 'hl.dispatch(hl.dsp.event("wslayout>>' + layout + '"))']);
  }
  function cycle(step, wsId) {
    const id = (wsId === undefined || wsId < 0) ? focusedWs : wsId;
    const cur = byWs[String(id)] || focused;
    let i = order.indexOf(cur);
    i = i < 0 ? 0 : (i + step + order.length) % order.length;
    set(order[i], id);
  }

  // ---------- leitura ----------
  property bool _pendingSwitch: false   // veio de uma troca (evento wslayout)
  property bool _quiet: true            // primeira leitura / reload: não mostra OSD
  function refresh() { debounce.restart(); }
  Timer { id: debounce; interval: 60; onTriggered: { if (!proc.running) proc.running = true; else again.restart(); } }
  Timer { id: again; interval: 120; onTriggered: root.refresh() }

  Process {
    id: proc
    command: ["sh", "-c", "hyprctl -j workspaces; echo '@@SPLIT@@'; hyprctl -j activeworkspace"]
    stdout: StdioCollector {
      onStreamFinished: {
        try {
          const parts = text.split("@@SPLIT@@");
          const map = {};
          for (const w of JSON.parse(parts[0])) map[String(w.id)] = w.tiledLayout;
          const act = JSON.parse(parts[1]);
          const prevWs = root.focusedWs, prev = root.focused;
          root.byWs = map;
          root.focusedWs = act.id;
          root.focused = act.tiledLayout || map[String(act.id)] || "";
          if (root._quiet) { root._quiet = false; root._pendingSwitch = false; return; }
          if (root._pendingSwitch) { root._pendingSwitch = false; root.layoutChanged(root.focused, "switch"); }
          else if (root.focused !== prev && prev !== "")
            root.layoutChanged(root.focused, act.id === prevWs ? "switch" : "workspace");
        } catch (e) {}
      }
    }
  }

  Connections {
    target: Hyprland
    function onRawEvent(event) {
      const n = event.name;
      if (n === "custom") {
        if (event.data.startsWith("wslayout>>")) { root._pendingSwitch = true; root.refresh(); }
      } else if (n === "configreloaded") {
        root._quiet = true; root.refresh();     // reload volta tudo pro padrão: atualiza sem OSD
      } else if (n === "workspacev2" || n === "focusedmonv2" || n === "createworkspacev2"
                 || n === "moveworkspacev2" || n === "activespecialv2" || n === "openwindow") {
        root.refresh();
      }
    }
  }
  Component.onCompleted: refresh()
}
