// [cabeçalho] BatteryWarn.qml — Aviso de bateria baixa por notificação (notify-send → notifications/).
// Avisa UMA vez ao cair para 20% e outra a 10% (crítico), só descarregando; ao ligar
// o carregador, volta a avisar na próxima descarga. Liga/desliga: ⚙ → Módulos → Bateria.
// Limites em battery/Battery.qml (lowAt / criticalAt). Instanciado em: shell.qml.

import Quickshell
import QtQuick
import "../bar"

Scope {
  id: root
  property var theme   // não usado; mantém o padrão dos outros módulos

  property string warned: ""   // "" | "low" | "critical" — último aviso dado nesta descarga

  function check() {
    if (!Battery.present || Battery.charging || Battery.full || !Battery.onBattery) { warned = ""; return; }
    if (!BarSettings.batteryWarn) return;
    if (Battery.level === "critical" && warned !== "critical") {
      warned = "critical";
      Quickshell.execDetached(["notify-send", "-a", "Bateria", "-u", "critical", "-i", "battery-caution",
                               "Bateria crítica: " + Battery.pct + "%", "Ligue o carregador agora."]);
    } else if (Battery.level === "low" && warned === "") {
      warned = "low";
      Quickshell.execDetached(["notify-send", "-a", "Bateria", "-u", "normal", "-i", "battery-low",
                               "Bateria baixa: " + Battery.pct + "%",
                               Battery.timeText ? "Restam cerca de " + Battery.timeText + "." : "Ligue o carregador."]);
    }
  }

  Connections {
    target: Battery
    function onPctChanged() { root.check(); }
    function onChargingChanged() { root.check(); }
    function onOnBatteryChanged() { root.check(); }
  }
  Component.onCompleted: check()
}
