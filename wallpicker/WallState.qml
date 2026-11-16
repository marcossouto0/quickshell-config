pragma Singleton

// [cabeçalho] WallState.qml — Lista as imagens da pasta (BarSettings.wallpaperDir), qual está em
// cada monitor (`hyprctl hyprpaper listactive`) e aplica via apply.sh. Usado em: WallPicker.qml.

import Quickshell
import Quickshell.Io
import QtQuick
import "../bar"

Singleton {
  id: root
  property bool open: false
  property var images: []            // caminhos absolutos
  property var active: ({})          // { "HDMI-A-1": "/caminho.png", ... }
  readonly property string dir: BarSettings.wallpaperDir.replace(/^~/, Quickshell.env("HOME"))
  readonly property string script: Quickshell.shellDir + "/wallpicker/apply.sh"

  function rescan() { scan.running = true; activeProc.running = true; }
  // monitor escolhido no seletor; se ele não existir nesta máquina (ou só há uma tela) → "both"
  readonly property string target: Quickshell.screens.length > 1
                                   && Quickshell.screens.some(s => s.name === BarSettings.wallpaperTarget)
                                   ? BarSettings.wallpaperTarget : "both"
  function apply(path) {
    const mons = Quickshell.screens.map(s => s.name).join(",");
    Quickshell.execDetached(["sh", "-c", '"$0" "$1" "$2" "$3"', script, path, root.target, mons]);
    if (BarSettings.wallpaperFollowTheme)
      Quickshell.execDetached(["quickshell", "ipc", "call", "theme", "wallpaper", path]);
    refreshActive.restart();
  }

  Process {
    id: scan
    command: ["sh", "-c", 'find "$0" -maxdepth 2 -type f \\( -iname "*.jpg" -o -iname "*.jpeg" -o -iname "*.png" -o -iname "*.webp" -o -iname "*.bmp" \\) 2>/dev/null | sort', root.dir]
    stdout: StdioCollector { onStreamFinished: root.images = text.split("\n").filter(l => l !== "") }
  }
  Process {
    id: activeProc
    command: ["hyprctl", "hyprpaper", "listactive"]
    stdout: StdioCollector {
      onStreamFinished: {
        const a = {};
        for (const l of text.split("\n")) { const i = l.indexOf(": "); if (i > 0) a[l.substring(0, i)] = l.substring(i + 2); }
        root.active = a;
      }
    }
  }
  Timer { id: refreshActive; interval: 1500; onTriggered: activeProc.running = true }
  onDirChanged: if (open) rescan()
  onOpenChanged: if (open) rescan()
}
