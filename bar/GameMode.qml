pragma Singleton

// [cabeçalho] GameMode.qml — Modo jogo: desliga animações/blur/sombras do Hyprland (`hyprctl eval`) e liga o Não perturbe.
// Estado em ~/.local/state/quickshell/gamemode.json. IPC: `quickshell ipc call gamemode toggle | on | off`.
// Usado em: Bar.qml (botão do controle).

import Quickshell
import Quickshell.Io
import QtQuick
import "../notifications"

// Game mode: turns off Hyprland animations, blur and shadows (via `hyprctl eval`,
// since this Hyprland uses the Lua config) and enables "Não perturbe".
// The previous values are read with `hyprctl getoption` first and saved to
// ~/.local/state/quickshell/gamemode.json so they can be restored even after a reload.
Singleton {
  id: root

  property bool enabled: false
  property bool busy: false
  property var saved: ({})
  readonly property string stateFilePath: Quickshell.env("HOME") + "/.local/state/quickshell/gamemode.json"

  function toggle() {
    if (busy) return;
    if (enabled) disable(); else enable();
  }

  function enable() {
    busy = true;
    readProc.running = true;
  }

  function disable() {
    const s = root.saved || {};
    const b = v => (v === false ? "false" : "true");
    applyProc.command = ["hyprctl", "eval",
      "hl.config({ animations = { enabled = " + b(s.animations) + " }, decoration = { blur = { enabled = " + b(s.blur) + " }, shadow = { enabled = " + b(s.shadow) + " } } })"];
    applyProc.next = "off";
    busy = true;
    applyProc.running = true;
  }

  function lua(off) {
    return "hl.config({ animations = { enabled = false }, decoration = { blur = { enabled = false }, shadow = { enabled = false } } })";
  }

  // 1) read current values
  Process {
    id: readProc
    running: false
    command: ["sh", "-c", "for o in animations:enabled decoration:blur:enabled decoration:shadow:enabled; do hyprctl getoption \"$o\" -j | tr -d '\\n'; echo; done"]
    stdout: StdioCollector {
      onStreamFinished: {
        const vals = [];
        for (const l of text.trim().split("\n")) {
          try {
            const j = JSON.parse(l);
            vals.push(j.bool !== undefined ? !!j.bool : (j.int !== undefined ? j.int !== 0 : true));
          } catch (e) { vals.push(true); }
        }
        root.saved = {
          animations: vals[0] !== false,
          blur: vals[1] !== false,
          shadow: vals[2] !== false,
          dnd: NotificationService.doNotDisturb
        };
        applyProc.command = ["hyprctl", "eval", root.lua(true)];
        applyProc.next = "on";
        applyProc.running = true;
      }
    }
    onExited: (code) => { if (code !== 0) root.busy = false; }
  }

  // 2) apply (on or off)
  Process {
    id: applyProc
    property string next: ""
    running: false
    stdout: StdioCollector {
      onStreamFinished: {
        const ok = text.trim() === "ok" || text.trim() === "";
        if (!ok) console.warn("game mode: hyprctl eval returned:", text.trim());
        if (applyProc.next === "on") {
          root.enabled = true;
          NotificationService.doNotDisturb = true;
          stateFile.setText(JSON.stringify({ enabled: true, saved: root.saved }) + "\n");
        } else {
          root.enabled = false;
          NotificationService.doNotDisturb = !!(root.saved && root.saved.dnd);
          stateFile.setText(JSON.stringify({ enabled: false }) + "\n");
        }
        root.busy = false;
      }
    }
    onExited: (code) => { if (code !== 0) root.busy = false; }
  }

  IpcHandler {
    target: "gamemode"
    function toggle(): void { root.toggle(); }
    function on(): void { if (!root.enabled) root.enable(); }
    function off(): void { if (root.enabled) root.disable(); }
  }

  Process {
    running: true
    command: ["mkdir", "-p", Quickshell.env("HOME") + "/.local/state/quickshell"]
    onExited: stateFile.path = root.stateFilePath
  }

  // restore state after a Quickshell reload/restart
  FileView {
    id: stateFile
    path: ""
    onLoaded: {
      try {
        const d = JSON.parse(text());
        if (d.enabled && d.saved) {
          root.saved = d.saved;
          root.enabled = true;
          NotificationService.doNotDisturb = true;
        }
      } catch (e) {}
    }
  }
}
