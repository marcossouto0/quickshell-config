pragma Singleton

// [cabeçalho] Time.qml — Hora e data em português pra barra. Formatos definidos em BarSettings (menu ⚙ → Relógio).
// Usado em: Bar.qml, SettingsPanel.qml, WeatherPanel.qml.

import Quickshell
import QtQuick

Singleton {
  id: root

  readonly property var weekdaysShort: ["dom", "seg", "ter", "qua", "qui", "sex", "sáb"]
  readonly property var weekdaysLong: ["domingo", "segunda-feira", "terça-feira", "quarta-feira", "quinta-feira", "sexta-feira", "sábado"]
  readonly property var monthsShort: ["jan", "fev", "mar", "abr", "mai", "jun", "jul", "ago", "set", "out", "nov", "dez"]
  readonly property var monthsLong: ["janeiro", "fevereiro", "março", "abril", "maio", "junho", "julho", "agosto", "setembro", "outubro", "novembro", "dezembro"]

  readonly property var now: clock.date

  // formats picked in the bar settings (BarSettings.clock24h / clockSeconds / dateFormat)
  readonly property var dateFormats: [
    { value: "short", label: "seg 16 nov" },
    { value: "numeric", label: "16/11" },
    { value: "full", label: "16/11/2026" },
    { value: "long", label: "segunda, 16 de nov" },
    { value: "weekday", label: "segunda-feira" },
    { value: "none", label: "Sem data" }
  ]

  // e.g. "14:05", "14:05:09", "2:05 PM"
  readonly property string timeString: Qt.formatDateTime(clock.date || new Date(),
    (BarSettings && BarSettings.clock24h === false ? "h:mm" : "HH:mm") + (BarSettings && BarSettings.clockSeconds ? ":ss" : "") + (BarSettings && BarSettings.clock24h === false ? " AP" : ""))

  readonly property string dateString: {
    const d = clock.date || new Date(), f = BarSettings ? BarSettings.dateFormat : "short";
    const dd = String(d.getDate()).padStart(2, "0"), mm = String(d.getMonth() + 1).padStart(2, "0");
    if (f === "none") return "";
    if (f === "numeric") return dd + "/" + mm;
    if (f === "full") return dd + "/" + mm + "/" + d.getFullYear();
    if (f === "long") return weekdaysLong[d.getDay()].replace("-feira", "") + ", " + d.getDate() + " de " + monthsShort[d.getMonth()];
    if (f === "weekday") return weekdaysLong[d.getDay()];
    return weekdaysShort[d.getDay()] + " " + d.getDate() + " " + monthsShort[d.getMonth()];
  }

  // e.g. "segunda-feira, 16 de novembro de 2026"
  readonly property string longDateString: {
    const d = clock.date || new Date();
    return weekdaysLong[d.getDay()] + ", " + d.getDate() + " de " + monthsLong[d.getMonth()] + " de " + d.getFullYear();
  }

  SystemClock {
    id: clock
    precision: BarSettings.clockSeconds ? SystemClock.Seconds : SystemClock.Minutes
  }
}
