pragma Singleton

// [cabeçalho] Pomodoro.qml — Timer Pomodoro (durações em BarSettings: menu ⚙ → Pomodoro).
// Estado do dia em ~/.local/state/quickshell/pomodoro.json. Avisa com notify-send + som (canberra-gtk-play, se houver).
// IPC: `quickshell ipc call pomodoro toggle | reset | skip`. Usado em: Bar.qml.

import Quickshell
import Quickshell.Io
import QtQuick

// Pomodoro: 25 min focus, 5 min break, 15 min long break after 4 focus sessions.
// Daily count persisted in ~/.local/state/quickshell/pomodoro.json
Singleton {
  id: root

  property int focusMin: BarSettings.pomoFocus
  property int shortMin: BarSettings.pomoShort
  property int longMin: BarSettings.pomoLong
  property int longEvery: BarSettings.pomoLongEvery
  onFocusMinChanged: if (mode === "idle") remaining = focusMin * 60

  // "idle" | "focus" | "short" | "long"
  property string mode: "idle"
  property bool running: false
  property int remaining: focusMin * 60
  readonly property int total: (mode === "short" ? shortMin : mode === "long" ? longMin : focusMin) * 60
  readonly property real progress: total > 0 ? 1 - remaining / total : 0
  property int cycle: 0            // focus sessions done in the current set (0..longEvery-1)
  property int todayCount: 0
  property string todayDate: ""

  readonly property string modeLabel: mode === "focus" ? "Foco" : mode === "short" ? "Pausa curta" : mode === "long" ? "Pausa longa" : "Pronto"
  readonly property string timeString: {
    const m = Math.floor(remaining / 60), s = remaining % 60;
    return (m < 10 ? "0" : "") + m + ":" + (s < 10 ? "0" : "") + s;
  }

  readonly property string stateDir: Quickshell.env("HOME") + "/.local/state/quickshell"

  function dateKey() { return Qt.formatDate(new Date(), "yyyy-MM-dd"); }
  function rollDate() {
    const k = dateKey();
    if (todayDate !== k) { todayDate = k; todayCount = 0; }
  }

  function toggle() {
    if (mode === "idle") { mode = "focus"; remaining = focusMin * 60; }
    running = !running;
  }
  function reset() {
    running = false;
    mode = "idle";
    cycle = 0;
    remaining = focusMin * 60;
  }
  function skip() { finishPhase(false); }

  function notify(title, body) {
    Quickshell.execDetached(["notify-send", "-a", "Pomodoro", title, body]);
    Quickshell.execDetached(["sh", "-c", "command -v canberra-gtk-play >/dev/null && canberra-gtk-play -i alarm-clock-elapsed || true"]);
  }

  function finishPhase(natural) {
    if (mode === "focus" || mode === "idle") {
      if (natural) {
        rollDate();
        todayCount += 1;
        save();
      }
      cycle += 1;
      if (cycle >= longEvery) {
        cycle = 0;
        mode = "long"; remaining = longMin * 60;
        if (natural) notify("Foco concluído 🍅", "Hora de uma pausa longa de " + longMin + " min. Sessões hoje: " + todayCount);
      } else {
        mode = "short"; remaining = shortMin * 60;
        if (natural) notify("Foco concluído 🍅", "Pausa de " + shortMin + " min. Sessões hoje: " + todayCount);
      }
      running = true;          // break starts by itself
    } else {
      mode = "focus"; remaining = focusMin * 60;
      running = false;         // next focus waits for you
      if (natural) notify("Pausa acabou", "Clique no timer para começar o próximo foco.");
    }
  }

  Timer {
    interval: 1000
    repeat: true
    running: root.running
    onTriggered: {
      if (root.remaining > 1) root.remaining -= 1;
      else { root.remaining = 0; root.finishPhase(true); }
    }
  }

  // `quickshell ipc call pomodoro toggle|reset|skip` (handy for keybinds)
  IpcHandler {
    target: "pomodoro"
    function toggle(): void { root.toggle(); }
    function reset(): void { root.reset(); }
    function skip(): void { root.skip(); }
  }

  // ---- persistence ----
  function save() {
    stateFile.setText(JSON.stringify({ date: root.todayDate, count: root.todayCount }) + "\n");
  }

  Process {
    running: true
    command: ["mkdir", "-p", root.stateDir]
    onExited: stateFile.path = root.stateDir + "/pomodoro.json"
  }

  FileView {
    id: stateFile
    path: ""
    onLoaded: {
      try {
        const d = JSON.parse(text());
        root.todayDate = d.date || "";
        root.todayCount = d.count || 0;
      } catch (e) {}
      root.rollDate();
    }
    onLoadFailed: root.rollDate()
  }

  // reset the daily count after midnight
  Timer {
    interval: 60000
    repeat: true
    running: true
    onTriggered: root.rollDate()
  }
}
