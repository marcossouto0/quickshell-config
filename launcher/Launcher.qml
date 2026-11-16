// [cabeçalho] Launcher.qml — Lançador de apps (substitui o rofi; pasta launcher/ é só dele).
// SUPER+ESPAÇO ou `quickshell ipc call launcher toggle | open | close`.
// Lista os apps de todas as pastas XDG (scan.sh: ~/.local/share, /usr/share, flatpak, snap),
// respeitando NoDisplay/Hidden/OnlyShowIn/NotShowIn/TryExec. Busca aproximada no nome, nome
// genérico, palavras-chave e comando; os que você mais abre sobem (~/.local/state/quickshell/launcher-usage.json).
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
  property string query: ""
  property var apps: []          // [{ id, name, generic, keywords, exec, icon, terminal }]
  property var usage: ({})       // { id: { n, t } }
  property var windows: []       // hyprctl clients (só pro ":")
  readonly property string home: Quickshell.env("HOME")
  readonly property string mode: query.startsWith("=") ? "calc" : query.startsWith(">") ? "run" : (query.startsWith(":") && BarSettings.launcherWindows) ? "win" : "apps"

  IpcHandler {
    target: "launcher"
    function toggle(): void { if (BarSettings.launcherEnabled) root.open = !root.open; }
    function open(): void { if (BarSettings.launcherEnabled) root.open = true; }
    function close(): void { root.open = false; }
    // abre já com um texto, ex.: `quickshell ipc call launcher search "=2*3"`
    function search(q: string): void { if (!BarSettings.launcherEnabled) return; root.initial = q; if (root.open) search.text = q; else root.open = true; }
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
    const list = [];
    for (const a of apps) {
      let s = 0;
      if (q) {
        s = Math.max(score(norm(a.name), q, true) * 3, score(norm(a.generic), q, false) * 2, score(norm(a.keywords), q, false) * 1.5, score(norm(a.exec.split(" ")[0].split("/").pop()), q, false));
        if (s <= 0) continue;
      }
      list.push({ kind: "app", app: a, name: a.name, generic: a.generic, icon: a.icon, s: s + freq(a.id) * (q ? 25 : 1000) });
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
              else if (ev.key === Qt.Key_Down || (ev.key === Qt.Key_N && ev.modifiers & Qt.ControlModifier)) { list.incrementCurrentIndex(); ev.accepted = true; }
              else if (ev.key === Qt.Key_Up || (ev.key === Qt.Key_P && ev.modifiers & Qt.ControlModifier)) { list.decrementCurrentIndex(); ev.accepted = true; }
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
          height: Math.min(contentHeight, 8 * 46)
          visible: count > 0
          clip: true
          model: root.results
          boundsBehavior: Flickable.StopAtBounds
          highlightMoveDuration: 0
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
            Column {
              anchors.left: ic.right; anchors.leftMargin: 10; anchors.right: parent.right; anchors.rightMargin: 10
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
              onEntered: list.currentIndex = row.index
              onClicked: root.activate(row.modelData, false)
            }
          }
        }
        Text {
          visible: list.count === 0
          width: parent.width; horizontalAlignment: Text.AlignHCenter; bottomPadding: 4
          text: root.mode === "calc" ? "Conta inválida" : root.mode === "run" ? "Digite um comando" : "Nada encontrado"
          color: root.theme.textMuted; font.pixelSize: 12; font.family: root.font
        }
      }
    }
  }
}
