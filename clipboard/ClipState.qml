pragma Singleton

// [cabeçalho] ClipState.qml — Dados do histórico da área de transferência.
// Fonte: o histórico do clipse (~/.config/clipse/clipboard_history.json), que já grava tudo via
// `clipse -listen` (startup.lua). Fixados ficam num arquivo próprio:
// ~/.local/state/quickshell/clipboard-pins.json (+ cópia das imagens em .../clipboard-pins/).
// Usado em: ClipboardPanel.qml.

import Quickshell
import Quickshell.Io
import QtQuick
import "../bar"

Singleton {
  id: root
  property bool open: false
  readonly property string home: Quickshell.env("HOME")
  readonly property string histPath: home + "/.config/clipse/clipboard_history.json"
  readonly property string pinsDir: home + "/.local/state/quickshell/clipboard-pins"
  property var history: []   // [{ value, recorded, filePath, pinned }]
  property var pins: []      // [{ value, filePath }]

  function isImage(e) { return !!e.filePath && e.filePath !== "null"; }
  function keyOf(e) { return isImage(e) ? "img:" + e.filePath.split("/").pop() : "txt:" + e.value; }
  function isPinned(e) { const k = keyOf(e); return pins.some(p => keyOf(p) === k); }

  // ---- ações ----
  function copy(e) {
    if (isImage(e)) Quickshell.execDetached(["sh", "-c", 'wl-copy --type image/png < "$0"', e.filePath]);
    else Quickshell.execDetached(["wl-copy", "--", e.value]);
  }
  function paste(e) {
    copy(e);
    open = false;
    if (BarSettings.clipboardAutoPaste)
      Quickshell.execDetached(["sh", Quickshell.shellDir + "/clipboard/paste.sh"]);
  }
  function togglePin(e) {
    const k = keyOf(e);
    if (isPinned(e)) {
      const p = pins.find(x => keyOf(x) === k);
      pins = pins.filter(x => keyOf(x) !== k);
      if (isImage(p) && p.filePath.indexOf(pinsDir) === 0) Quickshell.execDetached(["rm", "-f", p.filePath]);
    } else if (isImage(e)) {
      // copia a imagem: o clipse pode apagar o arquivo quando o histórico gira
      const dst = pinsDir + "/" + e.filePath.split("/").pop();
      Quickshell.execDetached(["sh", "-c", 'mkdir -p "$0" && cp -n "$1" "$2"', pinsDir, e.filePath, dst]);
      pins = [{ value: e.value, filePath: dst }].concat(pins);
    } else {
      pins = [{ value: e.value, filePath: "" }].concat(pins);
    }
    pinsFile.setText(JSON.stringify({ pins: pins }, null, 2));
  }
  function remove(e) {
    if (isPinned(e)) togglePin(e);
    const k = keyOf(e);
    const left = history.filter(x => keyOf(x) !== k);
    if (left.length === history.length) return;
    history = left;
    histFile.setText(JSON.stringify({ clipboardHistory: left }, null, 4));
  }
  // limpa o histórico do clipse (os fixados daqui ficam)
  function clearAll() {
    Quickshell.execDetached(["clipse", "-clear"]);
    reloadSoon.restart();
  }

  FileView {
    id: histFile
    path: root.histPath
    watchChanges: true
    onFileChanged: reload()
    onLoaded: {
      try { root.history = (JSON.parse(text()).clipboardHistory || []); } catch (err) { }
    }
  }
  FileView {
    id: pinsFile
    path: root.home + "/.local/state/quickshell/clipboard-pins.json"
    printErrors: false
    onLoaded: { try { root.pins = JSON.parse(text()).pins || []; } catch (err) { } }
  }
  Timer { id: reloadSoon; interval: 400; onTriggered: histFile.reload() }
  onOpenChanged: if (open) histFile.reload()
}
