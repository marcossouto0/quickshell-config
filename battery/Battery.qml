pragma Singleton

// [cabeçalho] Battery.qml — Estado da bateria via UPower (Quickshell.Services.UPower).
// Sem bateria (desktop) → present = false e a pílula some sozinha.
// Usado em: bar/Bar.qml (pílula) e battery/BatteryWarn.qml (aviso de bateria baixa).
// Pra remover a bateria inteira: veja o README (seção "Bateria").

import Quickshell
import Quickshell.Services.UPower
import QtQuick

Singleton {
  id: root

  // displayDevice = "bateria combinada" do UPower (soma das baterias do notebook)
  readonly property var dev: UPower.displayDevice
  readonly property bool present: !!dev && dev.ready && dev.isLaptopBattery && dev.isPresent
  readonly property int pct: present ? Math.round(dev.percentage * 100) : 0   // 0–100
  readonly property bool charging: present && (dev.state === UPowerDeviceState.Charging
                                               || dev.state === UPowerDeviceState.PendingCharge)
  readonly property bool full: present && dev.state === UPowerDeviceState.FullyCharged
  readonly property bool onBattery: UPower.onBattery
  // nível pra cor/aviso: "critical" ≤ criticalAt, "low" ≤ lowAt, "ok"
  readonly property int lowAt: 20
  readonly property int criticalAt: 10
  readonly property string level: pct <= criticalAt ? "critical" : pct <= lowAt ? "low" : "ok"

  // ícone Nerd Font: 󰂎 (0%) … 󰁹 (100%), raio quando carregando
  readonly property string icon: {
    if (!present) return "";
    if (charging || full) return "󰂄";
    const ic = ["󰂎", "󰁺", "󰁻", "󰁼", "󰁽", "󰁾", "󰁿", "󰂀", "󰂁", "󰂂", "󰁹"];
    return ic[Math.max(0, Math.min(10, Math.round(pct / 10)))];
  }

  // "1h 25min" restante (descarregando) ou até encher (carregando); "" se o UPower não souber
  function fmt(sec) {
    if (!sec || sec <= 0) return "";
    const h = Math.floor(sec / 3600), m = Math.round((sec % 3600) / 60);
    return h > 0 ? h + "h " + m + "min" : m + "min";
  }
  readonly property string timeText: !present ? "" : charging ? fmt(dev.timeToFull) : fmt(dev.timeToEmpty)
  readonly property string stateText: !present ? "sem bateria" : full ? "carregada"
                                    : charging ? "carregando" : "na bateria"
}
