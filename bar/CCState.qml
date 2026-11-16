pragma Singleton

// [cabeçalho] CCState.qml — Estado "aberta/fechada" da central de controle, compartilhado
// entre a barra (botão ) e controlcenter/ControlCenter.qml (o painel em si).
// `screenName` = monitor onde ela abre (o da barra clicada, ou o focado no atalho/IPC).
import Quickshell
import Quickshell.Hyprland
import QtQuick

Singleton {
  id: root
  property bool open: false
  property string screenName: ""

  function toggle(name) {
    const n = name || (Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : "");
    if (open && screenName === n) { open = false; return; }
    screenName = n;
    open = true;
  }
  function close() { open = false; }
}
