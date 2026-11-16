pragma Singleton

import Quickshell
import QtQuick

// ============================================================================
// Config.qml — constantes "de desenvolvedor" num lugar só.
//
// O que fica aqui: fontes, intervalos de atualização (polling), comandos
// externos e caminhos de arquivos de estado. Mudou aqui → o Quickshell
// recarrega sozinho ao salvar.
//
// O que NÃO fica aqui:
//   - cores      → tema atual (theme-switcher/Theme.qml + themes.json), acessado
//                  nos arquivos como `root.theme.<cor>` / `theme.<cor>`
//   - preferências do usuário (módulos visíveis, altura, opacidade, relógio,
//     Pomodoro…) → bar/BarSettings.qml (editadas pelo menu ⚙ da barra)
//
// Usado por: bar/SystemInfo.qml, bar/Weather.qml, bar/Bar.qml, bar/KeyboardLayout.qml.
// ============================================================================
Singleton {
  // ---------- fontes ----------
  // texto da barra/popups (Bar.qml repassa como `root.font`)
  readonly property string font: "JetBrains Mono Nerd Font"
  // ícones Nerd Font largos (a variante "Propo" desenha os glifos sem cortar)
  readonly property string iconFont: "JetBrainsMono Nerd Font Propo"

  // ---------- intervalos (ms) ----------
  readonly property int cpuInterval: 2000          // CPU (/proc/stat), RAM (/proc/meminfo) e temperatura
  readonly property int gpuInterval: 2000          // uso da GPU (gpu_busy_percent)
  readonly property int detailInterval: 2000       // top/ps nos popups de CPU/RAM (só com popup aberto)
  readonly property int netDebounce: 800           // espera após evento do `nmcli monitor`
  readonly property int netFallback: 30000         // releitura da rede mesmo sem eventos
  readonly property int diskInterval: 300000       // df / (5 min)
  readonly property int updatesInterval: 3600000   // checkupdates + yay (1 h)
  readonly property int updatesFirstDelay: 15000   // 1ª checagem depois do login
  readonly property int weatherInterval: 1800000   // clima (30 min)
  readonly property int weatherRetry: 300000       // nova tentativa se o clima falhar (5 min)

  // ---------- comandos externos ----------
  readonly property var btopCommand: ["kitty", "-1", "fish", "-c", "btop"]
  readonly property var nextLayoutCommand: ["hyprctl", "switchxkblayout", "current", "next"]

  // ---------- arquivos de estado ----------
  readonly property string stateDir: Quickshell.env("HOME") + "/.local/state/quickshell"
}
