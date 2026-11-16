pragma Singleton

// [cabeçalho] SystemInfo.qml — Dados do sistema pra barra: CPU, RAM, temperatura, GPU, rede, disco e atualizações.
// Lê /proc e /sys direto (sem processos a cada 2 s); rede por eventos do `nmcli monitor`.
// Detalhes caros (top/ps, VRAM…) só rodam com o popup aberto (contadores *DetailRefs).
// Intervalos em Config.qml. Usado em: Bar.qml.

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
  property int wifiSignal: -1          // 0-100 com Wi-Fi conectado; -1 = sem Wi-Fi
  property string networkIp: ""        // IPv4 de saída (ip route get)
  // ícone conforme o estado: sem rede / Wi-Fi (4 níveis de sinal) / cabo. Usado na barra e na central.
  readonly property string networkIcon: {
    if (networkType === "ethernet") return "󰈀";
    if (networkType === "wifi") {
      const s = wifiSignal;
      if (s < 0) return "󰖩";
      return s >= 75 ? "󰤨" : s >= 50 ? "󰤥" : s >= 25 ? "󰤢" : "󰤟";
    }
    return "󰖪";
  }
  property string temperature: "N/A"

  // Disk (/)
  property string diskUsage: ""
  property string diskDetail: ""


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

  // ---------- Detail data (CPU/RAM popups) ----------
  // History is cheap (computed from reads the bar already does).
  // Everything else is only polled while a CPU/RAM popup is open.
  readonly property int historyLength: 30          // 30 x 2s = 60s
  property var cpuHistory: []
  property var memHistory: []
  property real cpuValue: 0
  property real memValue: 0
  property var coreUsage: []
  property var _prevCores: []
  property int cpuDetailRefs: 0
  property int memDetailRefs: 0
  readonly property bool cpuDetail: cpuDetailRefs > 0
  readonly property bool memDetail: memDetailRefs > 0
  property string cpuModel: ""
  property string cpuFreq: ""
  property string loadAvg: ""
  property string uptime: ""
  property var topCpu: []
  property var topMem: []
  property int coreCount: 1
  // memory breakdown (KiB)
  property real memTotalKb: 0
  property real memUsedKb: 0
  property real memAvailKb: 0
  property real memCachedKb: 0
  property real memBuffersKb: 0
  property real swapTotalKb: 0
  property real swapUsedKb: 0
  property real zswapKb: 0
  property real zswappedKb: 0

  function pushHistory(arr, v) {
    const a = arr.slice(Math.max(0, arr.length - historyLength + 1));
    a.push(v);
    return a;
  }
  function gib(kb) { return (kb / 1048576).toFixed(1) + " GiB"; }
  function mib(kb) { return kb >= 1048576 ? gib(kb) : Math.round(kb / 1024) + " MiB"; }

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
      if (root._prevTotal > 0 && dTotal > 0) {
        root.cpuValue = 100 * (1 - dIdle / dTotal);
        root.cpuUsage = Math.round(root.cpuValue) + "%";
        root.cpuHistory = root.pushHistory(root.cpuHistory, root.cpuValue);
      }
      root._prevIdle = idle;
      root._prevTotal = total;

      // per-core usage (only while the CPU popup is open)
      const lines = text().split("\n");
      const cores = [];
      for (const l of lines) {
        if (!/^cpu\d+ /.test(l)) continue;
        const c = l.trim().split(/\s+/).slice(1).map(Number);
        let t = 0;
        for (let i = 0; i < Math.min(c.length, 8); i++) t += c[i];
        cores.push({ idle: c[3] + (c[4] || 0), total: t });
      }
      root.coreCount = Math.max(1, cores.length);
      if (root.cpuDetail) {
        const prev = root._prevCores;
        const usage = [];
        for (let i = 0; i < cores.length; i++) {
          const p = prev[i];
          if (p && cores[i].total - p.total > 0)
            usage.push(100 * (1 - (cores[i].idle - p.idle) / (cores[i].total - p.total)));
          else usage.push(0);
        }
        if (prev.length > 0) root.coreUsage = usage;
      }
      root._prevCores = cores;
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
        root.memValue = 100 * used / total;
        root.memoryUsage = root.memValue.toFixed(1) + "%";
        root.memoryDetail = (used / 1048576).toFixed(1) + " / " + (total / 1048576).toFixed(1) + " GiB";
        root.memHistory = root.pushHistory(root.memHistory, root.memValue);
        const g = k => Number((t.match(new RegExp("^" + k + ":\\s+(\\d+)", "m")) || [])[1] || 0);
        root.memTotalKb = total;
        root.memUsedKb = used;
        root.memAvailKb = avail;
        root.memCachedKb = g("Cached") + g("SReclaimable");
        root.memBuffersKb = g("Buffers");
        root.swapTotalKb = g("SwapTotal");
        root.swapUsedKb = g("SwapTotal") - g("SwapFree");
        root.zswapKb = g("Zswap");
        root.zswappedKb = g("Zswapped");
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
    interval: Config.cpuInterval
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
    // 1ª linha: "ethernet:Ethernet" | "wifi:<sinal>:<ssid>" | "disconnected:"; 2ª linha: "ip:<IPv4 de saída>"
    command: ["sh", "-c", "eth=$(nmcli -t -f type,state dev 2>/dev/null | grep '^ethernet:connected'); if [ -n \"$eth\" ]; then echo 'ethernet:Ethernet'; else wifi=$(nmcli -t -f active,signal,ssid dev wifi list --rescan no 2>/dev/null | grep '^yes' | head -1 | cut -d: -f2-); if [ -n \"$wifi\" ]; then echo \"wifi:$wifi\"; else echo 'disconnected:'; fi; fi; echo \"ip:$(ip -4 route get 1.1.1.1 2>/dev/null | sed -n 's/.* src \\([0-9.]*\\).*/\\1/p')\""]
    running: true
    stdout: StdioCollector {
      onStreamFinished: {
        const lines = text.trim().split("\n");
        const result = lines[0] || "";
        const colonIdx = result.indexOf(":");
        if (colonIdx < 0) return;
        const type = result.substring(0, colonIdx);
        let rest = result.substring(colonIdx + 1);
        if (type === "wifi") {
          const c = rest.indexOf(":");
          root.wifiSignal = parseInt(rest.substring(0, c));
          if (isNaN(root.wifiSignal)) root.wifiSignal = -1;
          rest = rest.substring(c + 1);
        } else root.wifiSignal = -1;
        root.networkType = type;
        root.networkInfo = rest.replace(/\\:/g, ":") || "Disconnected";
        const ipLine = lines.find(l => l.startsWith("ip:"));
        root.networkIp = ipLine ? ipLine.substring(3) : "";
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
    interval: Config.netDebounce
    onTriggered: netProc.running = true
  }

  // força do sinal não gera evento no `nmcli monitor`: relê mais vezes só quando está no Wi-Fi
  Timer {
    interval: Config.wifiSignalInterval
    running: root.networkType === "wifi"
    repeat: true
    onTriggered: netProc.running = true
  }

  Timer {
    interval: Config.netFallback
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
    interval: Config.diskInterval
    running: true
    repeat: true
    onTriggered: diskProc.running = true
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
    interval: Config.updatesInterval
    running: true
    repeat: true
    onTriggered: root.refreshUpdates()
  }

  // first check a bit after startup so it doesn't compete with login
  Timer {
    interval: Config.updatesFirstDelay
    running: true
    onTriggered: root.refreshUpdates()
  }

  // ---------- Detail pollers (only while a popup is open) ----------
  FileView {
    id: cpuinfoFile
    path: "/proc/cpuinfo"
    onLoaded: {
      const t = text();
      const m = t.match(/^model name\s*:\s*(.+)$/m);
      if (m) root.cpuModel = m[1].replace(/ with Radeon Graphics/, "").trim();
      const f = [];
      const re = /^cpu MHz\s*:\s*([\d.]+)/gm;
      let mm;
      while ((mm = re.exec(t)) !== null) f.push(Number(mm[1]));
      if (f.length) {
        const avg = f.reduce((a, b) => a + b, 0) / f.length;
        const max = Math.max(...f);
        root.cpuFreq = (avg / 1000).toFixed(2) + " GHz (máx " + (max / 1000).toFixed(2) + ")";
      }
    }
  }
  FileView {
    id: loadFile
    path: "/proc/loadavg"
    onLoaded: root.loadAvg = text().trim().split(/\s+/).slice(0, 3).join("  ")
  }
  FileView {
    id: uptimeFile
    path: "/proc/uptime"
    onLoaded: {
      const s = Math.floor(Number(text().trim().split(/\s+/)[0]) || 0);
      const d = Math.floor(s / 86400), h = Math.floor((s % 86400) / 3600), m = Math.floor((s % 3600) / 60);
      root.uptime = (d > 0 ? d + "d " : "") + h + "h " + m + "min";
    }
  }

  // top 5 by CPU: 2 quick samples from top so %CPU is current, not a lifetime average
  Process {
    id: topCpuProc
    running: false
    environment: ({ LC_ALL: "C" })
    command: ["sh", "-c", "top -b -n 2 -d 0.6 -w 512 -o %CPU | awk '$1==\"PID\"{n++; next} n==2 && $12 != \"top\" && $1 ~ /^[0-9]+$/ {print $1\"\\t\"$9\"\\t\"$12; c++} c==5{exit}'"]
    stdout: StdioCollector {
      onStreamFinished: {
        const out = [];
        for (const l of text.trim().split("\n")) {
          const f = l.split("\t");
          if (f.length < 3) continue;
          out.push({ pid: f[0], value: (Number(f[1]) || 0) / root.coreCount, name: f[2] });
        }
        root.topCpu = out;
      }
    }
  }

  // top 5 by resident memory
  Process {
    id: topMemProc
    running: false
    command: ["ps", "-eo", "pid=,rss=,comm=", "--sort=-rss"]
    stdout: StdioCollector {
      onStreamFinished: {
        const out = [];
        for (const l of text.trim().split("\n").slice(0, 5)) {
          const f = l.trim().split(/\s+/);
          if (f.length < 3) continue;
          out.push({ pid: f[0], kb: Number(f[1]) || 0, name: f.slice(2).join(" ") });
        }
        root.topMem = out;
      }
    }
  }

  Timer {
    interval: Config.detailInterval
    repeat: true
    triggeredOnStart: true
    running: root.cpuDetail || root.memDetail
    onTriggered: {
      loadFile.reload();
      uptimeFile.reload();
      if (root.cpuDetail) {
        cpuinfoFile.reload();
        if (!topCpuProc.running) topCpuProc.running = true;
      }
      if (root.memDetail && !topMemProc.running) topMemProc.running = true;
    }
  }

  // ---------- GPU (amdgpu sysfs) ----------
  property bool gpuAvailable: false
  property string gpuDir: ""
  property string gpuHwmon: ""
  property real gpuBusy: 0
  property var gpuHistory: []
  property int gpuDetailRefs: 0
  readonly property bool gpuDetail: gpuDetailRefs > 0
  property real vramUsed: 0
  property real vramTotal: 0
  property real gttUsed: 0
  property real gttTotal: 0
  property string gpuTemp: ""
  property string gpuClock: ""
  property string gpuPower: ""

  Process {
    id: gpuDiscovery
    running: true
    command: ["sh", "-c", "for f in /sys/class/drm/card*/device/gpu_busy_percent; do [ -r \"$f\" ] || continue; d=${f%/gpu_busy_percent}; echo \"$d\"; ls -d \"$d\"/hwmon/hwmon* 2>/dev/null | head -1; exit 0; done"]
    stdout: StdioCollector {
      onStreamFinished: {
        const l = text.trim().split("\n");
        if (!l[0]) return;
        root.gpuDir = l[0];
        root.gpuHwmon = l[1] || "";
        root.gpuAvailable = true;
      }
    }
  }

  FileView {
    id: gpuBusyFile
    path: root.gpuDir ? root.gpuDir + "/gpu_busy_percent" : ""
    onLoaded: {
      const v = parseInt(text().trim());
      if (isNaN(v)) return;
      root.gpuBusy = v;
      root.gpuHistory = root.pushHistory(root.gpuHistory, v);
    }
  }

  // detail files: one process reading them all, only while the GPU popup is open
  Process {
    id: gpuDetailProc
    running: false
    command: ["sh", "-c", "d=\"$1\"; h=\"$2\"; for f in \"$d/mem_info_vram_used\" \"$d/mem_info_vram_total\" \"$d/mem_info_gtt_used\" \"$d/mem_info_gtt_total\" \"$h/temp1_input\" \"$h/freq1_input\" \"$h/power1_average\" \"$h/power1_input\"; do cat \"$f\" 2>/dev/null || echo; done", "sh", root.gpuDir, root.gpuHwmon]
    stdout: StdioCollector {
      onStreamFinished: {
        const v = text.split("\n").map(x => Number(x.trim()) || 0);
        root.vramUsed = v[0]; root.vramTotal = v[1];
        root.gttUsed = v[2]; root.gttTotal = v[3];
        root.gpuTemp = v[4] ? Math.round(v[4] / 1000) + "°C" : "";
        root.gpuClock = v[5] ? Math.round(v[5] / 1e6) + " MHz" : "";
        const pw = v[6] || v[7];
        root.gpuPower = pw ? (pw / 1e6).toFixed(1) + " W" : "";
      }
    }
  }

  Timer {
    interval: Config.gpuInterval
    repeat: true
    running: root.gpuAvailable
    triggeredOnStart: true
    onTriggered: {
      gpuBusyFile.reload();
      if (root.gpuDetail && !gpuDetailProc.running) gpuDetailProc.running = true;
    }
  }
}
