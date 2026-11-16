// [cabeçalho] WeatherPanel.qml — Conteúdo do popup de clima (agora, detalhes, próximas horas, próximos dias).
// Usado em: Bar.qml (weatherPopup).

import QtQuick

// Content of the weather popup (Open-Meteo data from the Weather singleton).
Column {
  id: wp
  property var theme
  property string font: "JetBrains Mono Nerd Font"
  readonly property string iconFont: Config.iconFont
  spacing: 12

  function kindColor(code, isDay) {
    const k = Weather.kind(code);
    if (k === "sun") return isDay === false ? theme.textPrimary : theme.accentOrange;
    if (k === "rain") return theme.accentCyan;
    if (k === "storm") return theme.accentPrimary;
    if (k === "fog") return theme.textMuted;
    if (k === "snow") return theme.textPrimary;
    return theme.textSecondary;
  }
  function dayName(iso, i) {
    if (i === 0) return "Hoje";
    if (i === 1) return "Amanhã";
    const p = iso.split("-");
    const d = new Date(Number(p[0]), Number(p[1]) - 1, Number(p[2]));
    const n = Time.weekdaysShort[d.getDay()];
    return n.charAt(0).toUpperCase() + n.slice(1) + " " + d.getDate();
  }
  function updatedText() {
    if (!Weather.updatedAt) return "sem dados";
    const d = new Date(Weather.updatedAt);
    const same = d.toDateString() === new Date().toDateString();
    return "atualizado " + (same ? "às " : Qt.formatDateTime(d, "dd/MM ")) + Qt.formatDateTime(d, "HH:mm") + (Weather.stale ? " (offline)" : "");
  }

  // ---------- header ----------
  Item {
    width: parent.width
    height: 64

    Text {
      id: bigIcon
      anchors.left: parent.left
      anchors.verticalCenter: parent.verticalCenter
      text: Weather.available ? Weather.icon(Weather.current.code, Weather.current.isDay) : "\ue33d"
      color: Weather.available ? wp.kindColor(Weather.current.code, Weather.current.isDay) : wp.theme.textMuted
      font.pixelSize: 46
      font.family: wp.iconFont
    }
    Text {
      id: bigTemp
      anchors.left: bigIcon.right
      anchors.leftMargin: 12
      anchors.verticalCenter: parent.verticalCenter
      text: Weather.available ? Weather.current.temp + "°" : "--°"
      color: wp.theme.textPrimary
      font.pixelSize: 34
      font.bold: true
      font.family: wp.font
    }
    Column {
      anchors.left: bigTemp.right
      anchors.leftMargin: 12
      anchors.right: refreshBtn.left
      anchors.rightMargin: 6
      anchors.verticalCenter: parent.verticalCenter
      spacing: 2
      Text {
        width: parent.width
        text: Weather.available ? Weather.desc(Weather.current.code) : "Sem dados de clima"
        color: wp.theme.textPrimary
        font.pixelSize: 12
        font.bold: true
        font.family: wp.font
        elide: Text.ElideRight
      }
      Text {
        width: parent.width
        visible: Weather.available
        text: "Sensação " + Weather.current.feels + "°"
        color: wp.theme.textSecondary
        font.pixelSize: 11
        font.family: wp.font
        elide: Text.ElideRight
      }
      Text {
        width: parent.width
        visible: Weather.available
        text: "\uf063 " + (Weather.today.min ?? "-") + "°   \uf062 " + (Weather.today.max ?? "-") + "°"
        color: wp.theme.textSecondary
        font.pixelSize: 11
        font.family: wp.font
      }
    }
    // refresh
    Rectangle {
      id: refreshBtn
      anchors.right: parent.right
      anchors.top: parent.top
      width: 26; height: 26; radius: 8
      color: refreshArea.containsMouse ? wp.theme.bgHover : wp.theme.bgSurface
      border.width: 1
      border.color: wp.theme.bgBorder
      Text {
        id: refreshIcon
        anchors.centerIn: parent
        text: "󰑐"
        color: Weather.loading ? wp.theme.accentPrimary : wp.theme.textSecondary
        font.pixelSize: 14
        font.family: wp.iconFont
        RotationAnimation on rotation {
          running: Weather.loading
          from: 0; to: 360; duration: 900
          loops: Animation.Infinite
          onStopped: refreshIcon.rotation = 0
        }
      }
      MouseArea {
        id: refreshArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: Weather.refresh(false)
      }
    }
  }

  // ---------- details grid ----------
  Grid {
    visible: Weather.available
    width: parent.width
    columns: 3
    rowSpacing: 6
    columnSpacing: 6
    readonly property real cellW: (width - columnSpacing * 2) / 3

    Repeater {
      model: [
        { ic: "\ue373", label: "Umidade", value: (Weather.current.humidity ?? "-") + "%", col: wp.theme.accentCyan },
        { ic: "\ue34b", label: "Vento", value: (Weather.current.wind ?? "-") + " km/h", col: wp.theme.textSecondary },
        { ic: "\ue371", label: "Chuva", value: (Weather.today.rain ?? "-") + "%", col: wp.theme.accentPrimary },
        { ic: "\ue30d", label: "UV " + Weather.uvLabel(Weather.today.uv ?? 0), value: Math.round(Weather.today.uv ?? 0) + "", col: wp.theme.accentOrange },
        { ic: "\ue34c", label: "Nascer", value: Weather.hhmm(Weather.today.sunrise), col: wp.theme.accentOrange },
        { ic: "\ue34d", label: "Pôr do sol", value: Weather.hhmm(Weather.today.sunset), col: wp.theme.accentRed }
      ]
      Rectangle {
        required property var modelData
        width: parent.cellW
        height: 44
        radius: 10
        color: wp.theme.bgSurface
        border.width: 1
        border.color: wp.theme.bgBorder
        Text {
          id: cIcon
          anchors.left: parent.left
          anchors.leftMargin: 8
          anchors.verticalCenter: parent.verticalCenter
          width: 20
          horizontalAlignment: Text.AlignHCenter
          text: modelData.ic
          color: modelData.col
          font.pixelSize: 16
          font.family: wp.iconFont
        }
        Column {
          anchors.left: cIcon.right
          anchors.leftMargin: 6
          anchors.right: parent.right
          anchors.rightMargin: 4
          anchors.verticalCenter: parent.verticalCenter
          Text {
            width: parent.width
            text: modelData.value
            color: wp.theme.textPrimary
            font.pixelSize: 12
            font.bold: true
            font.family: wp.font
            elide: Text.ElideRight
          }
          Text {
            width: parent.width
            text: modelData.label
            color: wp.theme.textMuted
            font.pixelSize: 9
            font.family: wp.font
            elide: Text.ElideRight
          }
        }
      }
    }
  }

  // ---------- hourly ----------
  Text {
    visible: Weather.hourly.length > 0
    text: "Próximas horas"
    color: wp.theme.textMuted
    font.pixelSize: 10
    font.bold: true
    font.family: wp.font
  }
  ListView {
    id: hourList
    visible: Weather.hourly.length > 0
    width: parent.width
    height: 84
    orientation: ListView.Horizontal
    spacing: 6
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    model: Weather.hourly
    // wheel scrolls horizontally
    WheelHandler {
      onWheel: (ev) => {
        const delta = ev.angleDelta.y !== 0 ? ev.angleDelta.y : ev.angleDelta.x;
        hourList.contentX = Math.max(0, Math.min(hourList.contentWidth - hourList.width, hourList.contentX - delta));
      }
    }
    delegate: Rectangle {
      required property var modelData
      required property int index
      width: 50
      height: 84
      radius: 10
      color: index === 0 ? Qt.tint(wp.theme.bgSurface, Qt.rgba(wp.theme.accentPrimary.r, wp.theme.accentPrimary.g, wp.theme.accentPrimary.b, 0.18)) : wp.theme.bgSurface
      border.width: 1
      border.color: index === 0 ? Qt.rgba(wp.theme.accentPrimary.r, wp.theme.accentPrimary.g, wp.theme.accentPrimary.b, 0.5) : wp.theme.bgBorder
      Column {
        anchors.centerIn: parent
        spacing: 3
        Text {
          anchors.horizontalCenter: parent.horizontalCenter
          text: index === 0 ? "Agora" : Weather.hhmm(modelData.time).substring(0, 2) + "h"
          color: wp.theme.textSecondary
          font.pixelSize: 10
          font.family: wp.font
        }
        Text {
          anchors.horizontalCenter: parent.horizontalCenter
          text: Weather.icon(modelData.code, modelData.isDay)
          color: wp.kindColor(modelData.code, modelData.isDay)
          font.pixelSize: 18
          font.family: wp.iconFont
        }
        Text {
          anchors.horizontalCenter: parent.horizontalCenter
          text: modelData.temp + "°"
          color: wp.theme.textPrimary
          font.pixelSize: 12
          font.bold: true
          font.family: wp.font
        }
        Text {
          anchors.horizontalCenter: parent.horizontalCenter
          text: "\ue371" + (modelData.rain ?? 0) + "%"
          color: (modelData.rain ?? 0) >= 40 ? wp.theme.accentCyan : wp.theme.textMuted
          font.pixelSize: 9
          font.family: wp.iconFont
        }
      }
    }
  }

  // ---------- daily ----------
  Text {
    visible: Weather.daily.length > 0
    text: "Próximos dias"
    color: wp.theme.textMuted
    font.pixelSize: 10
    font.bold: true
    font.family: wp.font
  }
  Column {
    id: dailyCol
    visible: Weather.daily.length > 0
    width: parent.width
    spacing: 2
    readonly property int weekMin: { let m = 99; for (const d of Weather.daily) m = Math.min(m, d.min); return m; }
    readonly property int weekMax: { let m = -99; for (const d of Weather.daily) m = Math.max(m, d.max); return m; }

    Repeater {
      model: Weather.daily
      Item {
        required property var modelData
        required property int index
        width: dailyCol.width
        height: 26
        Text {
          id: dName
          anchors.left: parent.left
          anchors.verticalCenter: parent.verticalCenter
          width: 66
          text: wp.dayName(modelData.date, index)
          color: index === 0 ? wp.theme.textPrimary : wp.theme.textSecondary
          font.pixelSize: 11
          font.bold: index === 0
          font.family: wp.font
        }
        Text {
          id: dIcon
          anchors.left: dName.right
          anchors.verticalCenter: parent.verticalCenter
          width: 24
          horizontalAlignment: Text.AlignHCenter
          text: Weather.icon(modelData.code, true)
          color: wp.kindColor(modelData.code, true)
          font.pixelSize: 15
          font.family: wp.iconFont
        }
        Text {
          id: dRain
          anchors.left: dIcon.right
          anchors.leftMargin: 4
          anchors.verticalCenter: parent.verticalCenter
          width: 40
          text: (modelData.rain ?? 0) > 0 ? "\ue371" + modelData.rain + "%" : ""
          color: (modelData.rain ?? 0) >= 40 ? wp.theme.accentCyan : wp.theme.textMuted
          font.pixelSize: 10
          font.family: wp.iconFont
        }
        Text {
          id: dMin
          anchors.left: dRain.right
          anchors.verticalCenter: parent.verticalCenter
          width: 30
          horizontalAlignment: Text.AlignRight
          text: modelData.min + "°"
          color: wp.theme.textMuted
          font.pixelSize: 11
          font.family: wp.font
        }
        // range bar
        Rectangle {
          id: track
          anchors.left: dMin.right
          anchors.leftMargin: 8
          anchors.right: dMax.left
          anchors.rightMargin: 8
          anchors.verticalCenter: parent.verticalCenter
          height: 5
          radius: 3
          color: wp.theme.bgSurface
          readonly property real span: Math.max(1, dailyCol.weekMax - dailyCol.weekMin)
          Rectangle {
            x: track.width * (modelData.min - dailyCol.weekMin) / track.span
            width: Math.max(6, track.width * (modelData.max - modelData.min) / track.span)
            height: parent.height
            radius: 3
            gradient: Gradient {
              orientation: Gradient.Horizontal
              GradientStop { position: 0; color: wp.theme.accentCyan }
              GradientStop { position: 1; color: wp.theme.accentOrange }
            }
          }
        }
        Text {
          id: dMax
          anchors.right: parent.right
          anchors.verticalCenter: parent.verticalCenter
          width: 30
          horizontalAlignment: Text.AlignRight
          text: modelData.max + "°"
          color: wp.theme.textPrimary
          font.pixelSize: 11
          font.bold: true
          font.family: wp.font
        }
      }
    }
  }

  // ---------- footer ----------
  Item {
    width: parent.width
    height: 14
    Text {
      anchors.left: parent.left
      anchors.right: updText.left
      anchors.rightMargin: 8
      text: "󰍎 " + (Weather.location || "Localização desconhecida")
      color: wp.theme.textMuted
      font.pixelSize: 10
      font.family: wp.font
      elide: Text.ElideRight
    }
    Text {
      id: updText
      anchors.right: parent.right
      text: wp.updatedText() + " · Open-Meteo"
      color: Weather.stale ? wp.theme.accentOrange : wp.theme.textMuted
      font.pixelSize: 10
      font.family: wp.font
    }
  }
}
