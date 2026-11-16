pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

// Lightweight system info: reads /proc and /sys directly instead of
// spawning top/free/sensors every 2s. Network is event-driven (nmcli monitor).
Singleton {
  id: root

  property string cpuUsage: "0%"
  property string memoryUsage: "0%"
  property string memoryDetail: ""
  property string networkInfo: "Disconnected"
  property string networkType: "disconnected"
  property string temperature: "N/A"

  // Disk (/)
  property string diskUsage: ""
  property string diskDetail: ""

  // Weather (wttr.in)
  property bool weatherAvailable: false
  property string weatherIcon: ""
  property string weatherTemp: ""
  property string weatherDesc: ""
  property string weatherLocation: ""

  // Updates
  property bool updatesChecked: false
  property bool updatesToolMissing: false
  property bool updatesRunning: false
  property int repoUpdates: 0
  property int aurUpdates: 0
  readonly property int totalUpdates: repoUpdates + aurUpdates
  property var repoUpdateList: []
  property var aurUpdateList: []
  property string aurHelper: ""

  // ---------- CPU (/proc/stat delta) ----------
  property real _prevIdle: 0
  property real _prevTotal: 0

  FileView {
    id: statFile
    path: "/proc/stat"
    onLoaded: {
      const line = text().split("\n")[0];
      const f = line.trim().split(/\s+/).slice(1).map(Number);
      if (f.length < 4) return;
      const idle = f[3] + (f[4] || 0);
      let total = 0;
      for (let i = 0; i < Math.min(f.length, 8); i++) total += f[i];
      const dIdle = idle - root._prevIdle;
      const dTotal = total - root._prevTotal;
      if (root._prevTotal > 0 && dTotal > 0)
        root.cpuUsage = Math.round(100 * (1 - dIdle / dTotal)) + "%";
      root._prevIdle = idle;
      root._prevTotal = total;
    }
  }

  // ---------- Memory (/proc/meminfo) ----------
  FileView {
    id: memFile
    path: "/proc/meminfo"
    onLoaded: {
      const t = text();
      const total = Number((t.match(/MemTotal:\s+(\d+)/) || [])[1] || 0);
      const avail = Number((t.match(/MemAvailable:\s+(\d+)/) || [])[1] || 0);
      if (total > 0) {
        const used = total - avail;
        root.memoryUsage = (100 * used / total).toFixed(1) + "%";
        root.memoryDetail = (used / 1048576).toFixed(1) + " / " + (total / 1048576).toFixed(1) + " GiB";
      }
    }
  }

  // ---------- Temperature (/sys/class/hwmon) ----------
  FileView {
    id: tempFile
    path: ""
    onLoaded: {
      const v = parseInt(text().trim());
      root.temperature = isNaN(v) ? "N/A" : Math.round(v / 1000) + "°C";
    }
  }

  // Find the CPU sensor once (k10temp/zenpower/coretemp), fall back to thermal_zone0
  Process {
    id: tempDiscovery
    running: true
    command: ["sh", "-c", "for h in /sys/class/hwmon/hwmon*; do n=$(cat \"$h/name\" 2>/dev/null); case \"$n\" in k10temp|zenpower|coretemp) echo \"$h/temp1_input\"; exit 0;; esac; done; [ -r /sys/class/thermal/thermal_zone0/temp ] && echo /sys/class/thermal/thermal_zone0/temp"]
    stdout: StdioCollector {
      onStreamFinished: {
        const p = text.trim();
        if (p) tempFile.path = p;
      }
    }
  }

  Timer {
    interval: 2000
    running: true
    repeat: true
    triggeredOnStart: true
    onTriggered: {
      statFile.reload();
      memFile.reload();
      if (tempFile.path) tempFile.reload();
    }
  }

  // ---------- Network (event-driven + 30s fallback) ----------
  Process {
    id: netProc
    command: ["sh", "-c", "eth=$(nmcli -t -f type,state dev 2>/dev/null | grep '^ethernet:connected'); if [ -n \"$eth\" ]; then echo 'ethernet:Ethernet'; else wifi=$(nmcli -t -f active,ssid dev wifi list --rescan no 2>/dev/null | grep '^yes' | cut -d: -f2-); if [ -n \"$wifi\" ]; then echo \"wifi:$wifi\"; else echo 'disconnected:'; fi; fi"]
    running: true
    stdout: StdioCollector {
      onStreamFinished: {
        const result = text.trim();
        const colonIdx = result.indexOf(":");
        if (colonIdx < 0) return;
        root.networkType = result.substring(0, colonIdx);
        root.networkInfo = result.substring(colonIdx + 1).replace(/\\:/g, ":") || "Disconnected";
      }
    }
  }

  Process {
    id: netMonitor
    command: ["nmcli", "monitor"]
    running: true
    stdout: SplitParser {
      onRead: netDebounce.restart()
    }
  }

  Timer {
    id: netDebounce
    interval: 800
    onTriggered: netProc.running = true
  }

  Timer {
    interval: 30000
    running: true
    repeat: true
    onTriggered: {
      netProc.running = true;
      if (!netMonitor.running) netMonitor.running = true;
    }
  }

  // ---------- Disk usage of / (every 5 min) ----------
  Process {
    id: diskProc
    command: ["df", "-P", "-B1", "/"]
    running: true
    stdout: StdioCollector {
      onStreamFinished: {
        const lines = text.trim().split("\n");
        if (lines.length < 2) return;
        const f = lines[1].trim().split(/\s+/);
        const size = Number(f[1]), used = Number(f[2]), avail = Number(f[3]);
        if (!(size > 0)) return;
        root.diskUsage = f[4];
        const g = v => (v / 1073741824).toFixed(0);
        root.diskDetail = g(used) + " / " + g(size) + " GiB (" + g(avail) + " GiB livres)";
      }
    }
  }

  Timer {
    interval: 300000
    running: true
    repeat: true
    onTriggered: diskProc.running = true
  }

  // ---------- Weather (wttr.in, every 30 min, hidden if offline) ----------
  Process {
    id: weatherProc
    command: ["curl", "-sf", "-m", "10", "https://wttr.in/?format=%c|%t|%C|%l&lang=pt"]
    running: true
    stdout: StdioCollector {
      onStreamFinished: {
        const parts = text.trim().split("|");
        if (parts.length < 4 || text.indexOf("<") >= 0 || text.indexOf("Unknown") >= 0) {
          root.weatherAvailable = false;
          return;
        }
        root.weatherIcon = parts[0].trim();
        root.weatherTemp = parts[1].trim().replace(/^\+/, "");
        root.weatherDesc = parts[2].trim();
        root.weatherLocation = parts[3].trim();
        root.weatherAvailable = root.weatherTemp !== "";
      }
    }
    onExited: (code) => { if (code !== 0) { root.weatherAvailable = false; weatherRetry.start(); } }
  }

  Timer {
    id: weatherRetry
    interval: 300000
    onTriggered: weatherProc.running = true
  }

  Timer {
    interval: 1800000
    running: true
    repeat: true
    onTriggered: weatherProc.running = true
  }

  // ---------- Updates (pacman via checkupdates + AUR via yay/paru, every hour) ----------
  function refreshUpdates() {
    if (!updatesProc.running) {
      root.updatesRunning = true;
      updatesProc.running = true;
    }
  }

  Process {
    id: updatesProc
    command: ["sh", "-c", "if command -v checkupdates >/dev/null 2>&1; then checkupdates 2>/dev/null; else echo '@@NOCHECK'; fi; if command -v yay >/dev/null 2>&1; then echo '@@AUR yay'; yay -Qua 2>/dev/null; elif command -v paru >/dev/null 2>&1; then echo '@@AUR paru'; paru -Qua 2>/dev/null; fi; true"]
    running: false
    stdout: StdioCollector {
      onStreamFinished: {
        const lines = text.split("\n").map(l => l.trim()).filter(l => l.length > 0);
        const repo = [], aur = [];
        let inAur = false, missing = false, helper = "";
        for (const l of lines) {
          if (l === "@@NOCHECK") { missing = true; continue; }
          if (l.startsWith("@@AUR")) { inAur = true; helper = l.substring(6); continue; }
          (inAur ? aur : repo).push(l);
        }
        root.updatesToolMissing = missing;
        root.aurHelper = helper;
        root.repoUpdateList = repo;
        root.aurUpdateList = aur;
        root.repoUpdates = repo.length;
        root.aurUpdates = aur.length;
        root.updatesChecked = true;
        root.updatesRunning = false;
      }
    }
    onExited: root.updatesRunning = false
  }

  Timer {
    interval: 3600000
    running: true
    repeat: true
    onTriggered: root.refreshUpdates()
  }

  // first check a bit after startup so it doesn't compete with login
  Timer {
    interval: 15000
    running: true
    onTriggered: root.refreshUpdates()
  }
}
