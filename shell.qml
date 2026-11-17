//@ pragma UseQApplication
//@ pragma DefaultEnv QT_QPA_PLATFORMTHEME=gtk3
//@ pragma Env QS_NO_RELOAD_POPUP=1
//@ pragma Env QSG_RENDER_LOOP=threaded
//@ pragma Env QT_QUICK_FLICKABLE_WHEEL_DECELERATION=10000

// [cabeçalho] shell.qml — Ponto de entrada do Quickshell: instancia todos os módulos e passa o tema atual (ts.theme) pra cada um.
// Depende de: todas as pastas de módulo.
// Para desligar um módulo inteiro, comente a linha dele aqui.

import Quickshell
import Quickshell.Io
import QtQuick
import "bar"
// import "app-launcher"   // lançador antigo — trocado pelo launcher/ (os dois usam o IPC "launcher")
import "launcher"        // Lançador de apps — pra remover: apague esta linha e a "Launcher {", e descomente as 2 do AppLauncher
import "notifications"
import "theme-switcher"
import "wallpaper"
import "wallpicker"      // Seletor de papel de parede — pra remover: apague esta linha, a "WallPicker {" e a pasta wallpicker/
import "osd"
import "clipboard"       // Histórico da área de transferência — pra remover: apague esta linha, a "ClipboardPanel {" e a pasta clipboard/
import "monitor-manager"
import "gameoverlay"     // Overlay pra jogos — pra remover: apague esta linha, a "GameOverlay {" e a pasta gameoverlay/
import "idle-inhibitor"
import "overview"
import "controlcenter"
import "wslayout"        // Layout das janelas (OSD + indicador) — pra remover: apague esta linha, a "WsLayoutOSD {", o indicador/menu no bar/Bar.qml e a pasta wslayout/
import "battery"         // Bateria (notebook) — pra remover: apague esta linha, a "BatteryWarn {", a pílula no bar/Bar.qml e a pasta battery/
import "dock"            // Dock — pra remover: apague esta linha, a linha "Dock {" abaixo e a pasta dock/

Scope {
  ThemeSwitcher { id: ts }
  Bar { theme: ts.theme }
  // AppLauncher { theme: ts.theme }
  Launcher { theme: ts.theme }   // Lançador de apps (launcher/) — ver README
  NotificationPopup { theme: ts.theme }
  WallpaperManager { theme: ts.theme }
  WallPicker { theme: ts.theme }   // Seletor de papel de parede (wallpicker/) — ver README
  OSD { theme: ts.theme }
  ClipboardPanel { theme: ts.theme }   // Área de transferência (clipboard/) — ver README
  LayoutOSD { theme: ts.theme }
  WsLayoutOSD { theme: ts.theme }   // Layout das janelas (wslayout/) — ver README
  Overview { theme: ts.theme }
  ControlCenter { theme: ts.theme }
  BatteryWarn { theme: ts.theme }   // Aviso de bateria baixa (battery/) — ver README "Bateria"
  Dock { theme: ts.theme }   // Dock (dock/) — ver README "Dock"
  MonitorManager { theme: ts.theme }
  GameOverlay { theme: ts.theme }   // Overlay pra jogos (gameoverlay/) — ver README
  CaffeineToggle { theme: ts.theme }
}
