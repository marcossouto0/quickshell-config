// [cabeçalho] Launcher.qml — Lançador de apps (substitui o rofi; pasta launcher/ é só dele).
// SUPER+ESPAÇO ou `quickshell ipc call launcher toggle | open | close`.
// Lista os apps de todas as pastas XDG (scan.sh: ~/.local/share, /usr/share, flatpak, snap),
// respeitando NoDisplay/Hidden/OnlyShowIn/NotShowIn/TryExec. Busca aproximada no nome, nome
// genérico, palavras-chave e comando; os que você mais abre sobem (~/.local/state/quickshell/launcher-usage.json).
// Fixar: botão direito ou Ctrl+P; Ctrl+Shift+↑/↓ reordena (~/.local/state/quickshell/launcher-pins.json).
// Prefixos: "=" calculadora (Enter copia), ">" roda um comando (Ctrl+Enter roda no terminal), ":" janelas abertas.
// Teclado só fica preso enquanto está aberto. Remover: README "Lançador".

import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import Quickshell.Hyprland
import QtQuick
import "../bar"

Scope {
  id: root
  property var theme: DefaultTheme {}
  property string font: Config.font
  property bool open: false
  property string initial: ""
  signal setText(string q)
  property string query: ""
  property var apps: []          // [{ id, name, generic, keywords, exec, icon, terminal }]
  property var usage: ({})       // { id: { n, t } }
  property var pins: []          // ids fixados, na ordem que aparecem
  property var windows: []       // hyprctl clients (só pro ":")
  readonly property string home: Quickshell.env("HOME")
  readonly property string mode: query.startsWith("=") ? "calc" : query.startsWith(">") ? "run" : (query.startsWith(":") && BarSettings.launcherWindows) ? "win" : "apps"

  IpcHandler {
    target: "launcher"
    function toggle(): void { if (BarSettings.launcherEnabled) root.open = !root.open; }
    function open(): void { if (BarSettings.launcherEnabled) root.open = true; }
    function close(): void { root.open = false; }
    // abre já com um texto, ex.: `quickshell ipc call launcher search "=2*3"`
    function search(q: string): void { if (!BarSettings.launcherEnabled) return; root.initial = q; if (root.open) root.setText(q); else root.open = true; }
  }

  // ---------- apps ----------
  Process {
    id: scan
    running: true
    command: ["sh", Quickshell.shellDir + "/launcher/scan.sh"]
    stdout: StdioCollector { onStreamFinished: root.apps = root.parse(text) }
  }
  function parse(text) {
    const desk = (Quickshell.env("XDG_CURRENT_DESKTOP") || "Hyprland").split(":");
    const out = [];
    for (const l of text.split("\n")) {
      const f = l.split("\x1f");
      if (f.length < 14 || f[2] !== "Application" || !f[3] || !f[6]) continue;
      if (f[9] === "true" || f[10] === "true") continue;                     // NoDisplay / Hidden
      if (!BarSettings.launcherAllDesktops) {
        const only = f[11].split(";").filter(x => x), not = f[12].split(";").filter(x => x);
        if (only.length && !only.some(d => desk.indexOf(d) >= 0)) continue;  // OnlyShowIn=KDE etc.
        if (not.some(d => desk.indexOf(d) >= 0)) continue;
      }
      if (f[13] === "!missing") continue;                                    // TryExec não instalado
      out.push({ id: f[0], name: f[3], generic: f[4], keywords: f[5].replace(/;+/g, " ").trim(), exec: f[6], icon: f[7], terminal: f[8] === "true" });
    }
    return out;
  }

  // ---------- uso (frequência) ----------
  FileView {
    id: usageFile
    path: root.home + "/.local/state/quickshell/launcher-usage.json"
    printErrors: false
    onLoaded: { try { root.usage = JSON.parse(text()); } catch (e) { } }
  }
  function bump(id) {
    const u = Object.assign({}, usage);
    u[id] = { n: ((u[id] || {}).n || 0) + 1, t: Date.now() };
    usage = u;
    usageFile.setText(JSON.stringify(u));
  }
  // ---------- fixados ----------
  FileView {
    id: pinsFile
    path: root.home + "/.local/state/quickshell/launcher-pins.json"
    printErrors: false
    onLoaded: { try { root.pins = JSON.parse(text()).pins || []; } catch (e) { } }
  }
  function savePins(p) { pins = p; pinsFile.setText(JSON.stringify({ pins: p }, null, 2)); }
  function togglePin(id) { savePins(pins.indexOf(id) >= 0 ? pins.filter(x => x !== id) : pins.concat([id])); }
  // d = -1 sobe, +1 desce; devolve a nova posição (ou -1)
  function movePin(id, d) {
    const i = pins.indexOf(id), j = i + d;
    if (i < 0 || j < 0 || j >= pins.length) return -1;
    const p = pins.slice(); p[i] = p[j]; p[j] = id;
    savePins(p);
    return j;
  }

  function freq(id) {
    const u = usage[id];
    if (!u) return 0;
    const days = (Date.now() - u.t) / 86400000;
    return Math.log(1 + u.n) * (days < 1 ? 1.5 : days < 7 ? 1.2 : 1);
  }

  // ---------- busca aproximada ----------
  // fuzzy = true só no nome: aceita letras na ordem com poucas no meio (ex.: "zbr" -> Zen Browser)
  function score(s, q, fuzzy) {
    if (!s) return 0;
    const i = s.indexOf(q);
    if (i === 0) return 100;
    if (i > 0) return (/[\s\-_.\/;]/.test(s[i - 1]) ? 80 : 50) - Math.min(i, 20) * 0.5;
    if (!fuzzy || q.length < 2) return 0;
    let p = 0, run = 0, pts = 0, first = -1, last = -1;
    for (let k = 0; k < s.length && p < q.length; k++) {
      if (s[k] === q[p]) { if (first < 0) first = k; last = k; p++; run++; pts += run + (k === 0 || /[\s\-_.]/.test(s[k - 1]) ? 2 : 0); } else run = 0;
    }
    if (p < q.length || (last - first + 1) > q.length * 2 + 2) return 0;
    return Math.min(45, 5 + pts * 2);
  }
  function norm(s) { return s.normalize("NFD").replace(/[\u0300-\u036f]/g, "").toLowerCase(); }

  readonly property var results: {
    if (mode === "calc") {
      const r = calc(query.substring(1));
      return r === null ? [] : [{ kind: "calc", name: r, generic: query.substring(1).trim() + " =", icon: "accessories-calculator" }];
    }
    if (mode === "run") {
      const c = query.substring(1).trim();
      return c ? [{ kind: "run", name: c, generic: "Enter roda · Ctrl+Enter roda no terminal", icon: "utilities-terminal" }] : [];
    }
    if (mode === "win") {
      const q = norm(query.substring(1).trim());
      return windows.filter(w => !q || norm(w.title + " " + w.class).indexOf(q) >= 0)
        .map(w => ({ kind: "win", name: w.title || w.class, generic: w.class + " · área " + w.workspace.name, icon: iconFor(w.class), address: w.address }));
    }
    const q = norm(query.trim());
    if (!q) {
      // busca vazia: "Fixados" (na ordem escolhida) e depois o resto
      const byId = {};
      for (const a of apps) byId[a.id] = a;
      const top = pins.filter(id => byId[id]).map(id => { const a = byId[id]; return { kind: "app", app: a, name: a.name, generic: a.generic, icon: a.icon, pinned: true, sec: "Fixados" }; });
      const rest = apps.filter(a => pins.indexOf(a.id) < 0)
        .map(a => ({ kind: "app", app: a, name: a.name, generic: a.generic, icon: a.icon, pinned: false, sec: top.length ? "Todos os apps" : "", s: freq(a.id) }));
      rest.sort((x, y) => y.s - x.s || x.name.localeCompare(y.name));
      return top.concat(rest);
    }
    const list = [];
    for (const a of apps) {
      let s = 0;
      if (q) {
        s = Math.max(score(norm(a.name), q, true) * 3, score(norm(a.generic), q, false) * 2, score(norm(a.keywords), q, false) * 1.5, score(norm(a.exec.split(" ")[0].split("/").pop()), q, false));
        if (s <= 0) continue;
      }
      const pin = pins.indexOf(a.id) >= 0;
      list.push({ kind: "app", app: a, name: a.name, generic: a.generic, icon: a.icon, pinned: pin, sec: "", s: s + freq(a.id) * 25 + (pin ? 150 : 0) });
    }
    list.sort((x, y) => y.s - x.s || x.name.localeCompare(y.name));
    return list;
  }

  function iconFor(cls) {
    const a = apps.find(x => x.id.toLowerCase() === (cls || "").toLowerCase() || x.id.toLowerCase().endsWith("." + (cls || "").toLowerCase()));
    return a ? a.icon : (cls || "").toLowerCase();
  }

  // ---------- calculadora ----------
  function calc(e) {
    e = e.trim().replace(/,/g, ".").replace(/×/g, "*").replace(/÷/g, "/");
    if (!e) return null;
    if (!/^[0-9+\-*/%^().\s a-z]*$/i.test(e)) return null;
    const words = e.match(/[a-z]+/gi) || [];
    const ok = ["sqrt", "sin", "cos", "tan", "log", "ln", "abs", "round", "floor", "ceil", "pi", "e", "pow", "min", "max"];
    if (words.some(w => ok.indexOf(w.toLowerCase()) < 0)) return null;
    const js = e.replace(/\^/g, "**").replace(/\bln\b/gi, "Math.log").replace(/\blog\b/gi, "Math.log10")
      .replace(/\bpi\b/gi, "Math.PI").replace(/\be\b/g, "Math.E")
      .replace(/\b(sqrt|sin|cos|tan|abs|round|floor|ceil|pow|min|max)\b/gi, m => "Math." + m.toLowerCase());
    try {
      const v = (new Function("return (" + js + ");"))();
      if (typeof v !== "number" || !isFinite(v)) return null;
      return String(Math.round(v * 1e10) / 1e10).replace(".", ",");
    } catch (err) { return null; }
  }

  // ---------- ações ----------
  function launch(a) {
    let cmd = a.exec.replace(/%[fFuUdDnNickvm]/g, "").replace(/%%/g, "%").trim();
    if (a.terminal) cmd = "kitty -e " + cmd;
    Quickshell.execDetached(["sh", "-c", "cd ~ && exec " + cmd]);
    bump(a.id);
  }
  function activate(r, ctrl) {
    if (!r) return;
    if (r.kind === "app") launch(r.app);
    else if (r.kind === "calc") Quickshell.execDetached(["wl-copy", "--", r.name.replace(",", ".")]);
    else if (r.kind === "run") Quickshell.execDetached(["sh", "-c", ctrl ? "kitty -e fish -c \"$0; read -P 'Enter pra fechar'\"" : "cd ~ && $0", r.name]);
    else if (r.kind === "win") Quickshell.execDetached(["hyprctl", "dispatch", 'hl.dsp.focus({ window = "address:' + r.address + '" })']);
    open = false;
  }

  Process {
    id: clientsProc
    command: ["hyprctl", "clients", "-j"]
    stdout: StdioCollector { onStreamFinished: { try { root.windows = JSON.parse(text).filter(w => w.mapped && w.workspace.id > 0); } catch (e) { } } }
  }
  onModeChanged: if (mode === "win") clientsProc.running = true
  onOpenChanged: if (open) { query = ""; scan.running = true; }
  Connections { target: BarSettings; function onLauncherAllDesktopsChanged() { scan.running = true; } }

  // ---------- janela ----------
  // janela criada só quando precisa (e destruída 5s depois de fechar) — libera RAM/GPU
  LazyHold { id: winHold; when: root.open; delay: 5000 }
  LazyLoader {
    active: winHold.active
  PanelWindow {
    id: win
    visible: root.open
    screen: Quickshell.screens.find(s => Hyprland.focusedMonitor && s.name === Hyprland.focusedMonitor.name) || Quickshell.screens[0]
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-launcher"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    anchors { top: true; bottom: true; left: true; right: true }
    onVisibleChanged: if (visible) { search.text = root.initial; root.initial = ""; list.currentIndex = 0; search.forceActiveFocus(); }
    Connections { target: root; function onSetText(q) { search.text = q; root.initial = ""; } }
    Component.onCompleted: if (visible) { search.text = root.initial; root.initial = ""; list.currentIndex = 0; search.forceActiveFocus(); }

    MouseArea { anchors.fill: parent; onClicked: root.open = false }

    Rectangle {
      anchors.horizontalCenter: parent.horizontalCenter
      y: Math.round(parent.height * 0.18)
      width: 560
      height: col.implicitHeight + 24
      radius: 16
      color: root.theme.bgBase
      border.width: 1; border.color: root.theme.bgBorder
      MouseArea { anchors.fill: parent }

      Column {
        id: col
        x: 12; y: 12; width: parent.width - 24
        spacing: 8

        Rectangle {
          width: parent.width; height: 40; radius: 10
          color: root.theme.bgSurface; border.width: 1; border.color: root.theme.accentPrimary
          Text {
            id: sIcon; x: 12; anchors.verticalCenter: parent.verticalCenter
            text: root.mode === "calc" ? "󰃬" : root.mode === "run" ? "" : root.mode === "win" ? "" : ""
            color: root.theme.accentPrimary; font.pixelSize: 15; font.family: root.font
          }
          TextInput {
            id: search
            anchors.left: sIcon.right; anchors.leftMargin: 10; anchors.right: parent.right; anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            color: root.theme.textPrimary; font.pixelSize: 14; font.family: root.font
            onTextChanged: { root.query = text; list.currentIndex = 0; }
            Keys.onPressed: (ev) => {
              if (ev.key === Qt.Key_Escape) { root.open = false; ev.accepted = true; }
              else if ((ev.key === Qt.Key_Up || ev.key === Qt.Key_Down) && (ev.modifiers & Qt.ControlModifier) && (ev.modifiers & Qt.ShiftModifier)) {
                // reordena os fixados (só com a busca vazia, onde eles aparecem em ordem)
                const r = root.results[list.currentIndex];
                if (root.query.trim() === "" && r && r.pinned) {
                  const j = root.movePin(r.app.id, ev.key === Qt.Key_Up ? -1 : 1);
                  if (j >= 0) list.currentIndex = j;
                }
                ev.accepted = true;
              }
              else if (ev.key === Qt.Key_P && (ev.modifiers & Qt.ControlModifier)) {
                const r = root.results[list.currentIndex];
                if (r && r.kind === "app") root.togglePin(r.app.id);
                ev.accepted = true;
              }
              else if (ev.key === Qt.Key_Down || ((ev.key === Qt.Key_N || ev.key === Qt.Key_J) && ev.modifiers & Qt.ControlModifier)) { list.incrementCurrentIndex(); ev.accepted = true; }
              else if (ev.key === Qt.Key_Up || (ev.key === Qt.Key_K && ev.modifiers & Qt.ControlModifier)) { list.decrementCurrentIndex(); ev.accepted = true; }
              else if (ev.key === Qt.Key_PageDown) { list.currentIndex = Math.min(list.count - 1, list.currentIndex + 8); ev.accepted = true; }
              else if (ev.key === Qt.Key_PageUp) { list.currentIndex = Math.max(0, list.currentIndex - 8); ev.accepted = true; }
              else if (ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter) { root.activate(root.results[list.currentIndex], ev.modifiers & Qt.ControlModifier); ev.accepted = true; }
            }
            Text {
              visible: parent.text === ""
              text: "Buscar apps…   = calcular   > comando" + (BarSettings.launcherWindows ? "   : janelas" : "")
              color: root.theme.textMuted; font: parent.font
            }
          }
        }

        ListView {
          id: list
          width: parent.width
          height: Math.min(contentHeight, 8 * 46 + 44)
          visible: count > 0
          clip: true
          model: root.results
          boundsBehavior: Flickable.StopAtBounds
          highlightMoveDuration: 0
          section.property: "sec"
          section.delegate: Item {
            required property string section
            width: list.width
            height: section === "" ? 0 : 22
            Text {
              visible: parent.section !== ""
              x: 8; anchors.bottom: parent.bottom; anchors.bottomMargin: 3
              text: (parent.section === "Fixados" ? "󰐃  " : "") + parent.section
              color: root.theme.accentPrimary; font.pixelSize: 10; font.bold: true; font.family: root.font
            }
          }
          delegate: Rectangle {
            id: row
            required property var modelData
            required property int index
            width: list.width; height: 46; radius: 10
            color: ListView.isCurrentItem ? root.theme.bgSurface : "transparent"
            border.width: ListView.isCurrentItem ? 1 : 0; border.color: root.theme.bgBorder
            IconImage {
              id: ic
              x: 8; anchors.verticalCenter: parent.verticalCenter
              implicitSize: 30
              source: Quickshell.iconPath(row.modelData.icon || "", "application-x-executable")
            }
            Text {
              id: pinMark
              visible: !!row.modelData.pinned
              anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter
              text: "󰐃"
              color: root.theme.accentOrange; font.pixelSize: 13; font.family: root.font
            }
            Column {
              anchors.left: ic.right; anchors.leftMargin: 10; anchors.right: pinMark.visible ? pinMark.left : parent.right; anchors.rightMargin: 10
              anchors.verticalCenter: parent.verticalCenter
              Text {
                width: parent.width; elide: Text.ElideRight
                text: row.modelData.name
                color: root.theme.textPrimary; font.pixelSize: row.modelData.kind === "calc" ? 16 : 13; font.bold: row.modelData.kind === "calc"; font.family: root.font
              }
              Text {
                visible: text !== ""
                width: parent.width; elide: Text.ElideRight
                text: row.modelData.generic || ""
                color: root.theme.textMuted; font.pixelSize: 10; font.family: root.font
              }
            }
            MouseArea {
              anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
              acceptedButtons: Qt.LeftButton | Qt.RightButton
              onEntered: list.currentIndex = row.index
              onClicked: (m) => {
                if (m.button === Qt.RightButton) { if (row.modelData.kind === "app") root.togglePin(row.modelData.app.id); }
                else root.activate(row.modelData, false);
              }
            }
          }
        }
        Text {
          visible: list.count === 0
          width: parent.width; horizontalAlignment: Text.AlignHCenter; bottomPadding: 4
          text: root.mode === "calc" ? "Conta inválida" : root.mode === "run" ? "Digite um comando" : "Nada encontrado"
          color: root.theme.textMuted; font.pixelSize: 12; font.family: root.font
        }
        // dica dos atalhos
        Text {
          visible: root.mode === "apps"
          width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
          text: "Enter abre · Ctrl+P ou botão direito fixa · Ctrl+Shift+↑↓ reordena fixados · Esc fecha"
          color: root.theme.textMuted; font.pixelSize: 9; font.family: root.font
        }
      }
    }
  }
  }
}
