pragma Singleton

import Quickshell
import QtQuick

Singleton {
  id: root

  readonly property var weekdaysShort: ["dom", "seg", "ter", "qua", "qui", "sex", "sáb"]
  readonly property var weekdaysLong: ["domingo", "segunda-feira", "terça-feira", "quarta-feira", "quinta-feira", "sexta-feira", "sábado"]
  readonly property var monthsShort: ["jan", "fev", "mar", "abr", "mai", "jun", "jul", "ago", "set", "out", "nov", "dez"]
  readonly property var monthsLong: ["janeiro", "fevereiro", "março", "abril", "maio", "junho", "julho", "agosto", "setembro", "outubro", "novembro", "dezembro"]

  readonly property var now: clock.date

  // 24h, e.g. "14:05"
  readonly property string timeString: Qt.formatDateTime(clock.date, "HH:mm")

  // e.g. "seg 16 nov"
  readonly property string dateString: {
    const d = clock.date;
    return weekdaysShort[d.getDay()] + " " + d.getDate() + " " + monthsShort[d.getMonth()];
  }

  // e.g. "segunda-feira, 16 de novembro de 2026"
  readonly property string longDateString: {
    const d = clock.date;
    return weekdaysLong[d.getDay()] + ", " + d.getDate() + " de " + monthsLong[d.getMonth()] + " de " + d.getFullYear();
  }

  SystemClock {
    id: clock
    precision: SystemClock.Minutes
  }
}
