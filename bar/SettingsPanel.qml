// [cabeçalho] SettingsPanel.qml — Conteúdo do menu ⚙ “Personalizar barra” (abas Módulos/Aparência/Relógio/Pomodoro/Notificações/Tema).
// Cada controle grava direto em BarSettings. Usado em: Bar.qml (settingsPopup).

import Quickshell
import QtQuick
import "../notifications"

// Content of the bar settings popup. Every control writes straight into
// BarSettings (persisted + applied live).
Column {
  id: sp
  property var theme
  property string font: "JetBrains Mono Nerd Font"
  property string tab: "modules"
  spacing: 10

  // ---------- header ----------
  Item {
    width: parent.width
    height: 22
    Text {
      anchors.left: parent.left
      anchors.verticalCenter: parent.verticalCenter
      text: "󰒓  Personalizar barra"
      color: sp.theme.textPrimary
      font.pixelSize: 13
      font.bold: true
      font.family: sp.font
    }
    Text {
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      text: "botão direito na barra também abre"
      color: sp.theme.textMuted
      font.pixelSize: 9
      font.family: sp.font
    }
  }

  // abas: chips com ícone + nome inteiro; quebram em duas linhas quando não cabem
  Flow {
    id: tabsFlow
    width: parent.width
    spacing: 4
    Repeater {
      model: [
        { value: "modules", label: "Módulos", ic: "󰕮" },
        { value: "look", label: "Aparência", ic: "󰏘" },
        { value: "clock", label: "Relógio", ic: "\uf017" },
        { value: "pomo", label: "Pomodoro", ic: "󰔛" },
        { value: "notif", label: "Notificações", ic: "󰂚" },
        { value: "theme", label: "Tema", ic: "󰸌" }
      ]
      Rectangle {
        required property var modelData
        readonly property bool sel: sp.tab === modelData.value
        width: tabRow.implicitWidth + 16
        height: 26
        radius: 8
        color: sel ? Qt.rgba(sp.theme.accentPrimary.r, sp.theme.accentPrimary.g, sp.theme.accentPrimary.b, 0.28)
             : tabArea.containsMouse ? sp.theme.bgHover : sp.theme.bgSurface
        border.width: 1
        border.color: sel ? Qt.rgba(sp.theme.accentPrimary.r, sp.theme.accentPrimary.g, sp.theme.accentPrimary.b, 0.6) : sp.theme.bgBorder
        Behavior on color { ColorAnimation { duration: 120 } }
        Row {
          id: tabRow
          anchors.centerIn: parent
          spacing: 5
          Text { anchors.verticalCenter: parent.verticalCenter; text: modelData.ic; color: sel ? sp.theme.accentPrimary : sp.theme.textMuted; font.pixelSize: 12; font.family: Config.iconFont }
          Text { anchors.verticalCenter: parent.verticalCenter; text: modelData.label; color: sel ? sp.theme.textPrimary : sp.theme.textSecondary; font.pixelSize: 11; font.bold: sel; font.family: sp.font }
        }
        MouseArea { id: tabArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: sp.tab = modelData.value }
      }
    }
  }

  // ---------- Módulos ----------
  Grid {
    visible: sp.tab === "modules"
    width: parent.width
    columns: 2
    columnSpacing: 6
    rowSpacing: 2
    Repeater {
      model: [
        { key: "showClock", label: "Relógio", ic: "\uf017", col: "accentPrimary" },
        { key: "showWorkspaces", label: "Workspaces", ic: "\uf009", col: "accentPrimary" },
        { key: "showMedia", label: "Música", ic: "\uf001", col: "accentGreen" },
        { key: "showTitle", label: "Título da janela", ic: "\uf2d0", col: "textSecondary" },
        { key: "showWeather", label: "Clima", ic: "\ue302", col: "accentOrange" },
        { key: "showUpdates", label: "Atualizações", ic: "󰏔", col: "accentOrange" },
        { key: "showVolume", label: "Volume", ic: "\uf028", col: "accentPrimary" },
        { key: "showCpu", label: "CPU", ic: "\uf4bc", col: "accentCyan" },
        { key: "showRam", label: "RAM", ic: "\uefc5", col: "accentGreen" },
        { key: "showGpu", label: "GPU", ic: "󰢮", col: "accentPrimary" },
        { key: "showDisk", label: "Disco", ic: "󰋊", col: "accentOrange" },
        { key: "showNetwork", label: "Rede", ic: "󰈀", col: "accentGreen" },
        { key: "showTemp", label: "Temperatura", ic: "󰔏", col: "accentRed" },
        { key: "showLayout", label: "Layout do teclado", ic: "\uf11c", col: "accentCyan" },
        { key: "showMic", label: "Microfone", ic: "󰍬", col: "accentGreen" },
        { key: "showPomodoro", label: "Pomodoro", ic: "󰔛", col: "accentOrange" },
        { key: "showGameMode", label: "Modo jogo", ic: "󰊗", col: "accentGreen" },
        { key: "showNotifications", label: "Notificações", ic: "󰂚", col: "textPrimary" },
        { key: "showTray", label: "Bandeja", ic: "\uf0c9", col: "textSecondary" },
        { key: "layoutOsd", label: "OSD de layout", ic: "󰌌", col: "accentCyan" },
        { key: "overviewLive", label: "Miniaturas (Alt+Tab)", ic: "󰕰", col: "accentPrimary" },
        { key: "controlCenter", label: "Central de controle", ic: "\uf1de", col: "accentPrimary" },
        { key: "ccHideCovered", label: "Ocultar o que está na central", ic: "󰘓", col: "textSecondary" }
      ]
      SToggle {
        required property var modelData
        width: (sp.width - 6) / 2
        theme: sp.theme
        font: sp.font
        icon: modelData.ic
        iconColor: sp.theme[modelData.col]
        label: modelData.label
        checked: BarSettings[modelData.key]
        onToggled: (v) => BarSettings[modelData.key] = v
      }
    }
  }

  // ---------- Aparência ----------
  Column {
    visible: sp.tab === "look"
    width: parent.width
    spacing: 8

    Text { text: "Posição"; color: sp.theme.textSecondary; font.pixelSize: 11; font.family: sp.font }
    SSegment {
      width: parent.width
      theme: sp.theme
      font: sp.font
      options: [{ value: "top", label: "󰅃 Topo" }, { value: "bottom", label: "󰅀 Base" }]
      current: BarSettings.position
      onPicked: (v) => BarSettings.position = v
    }
    Text { text: "Estilo"; color: sp.theme.textSecondary; font.pixelSize: 11; font.family: sp.font }
    SSegment {
      width: parent.width
      theme: sp.theme
      font: sp.font
      options: [{ value: true, label: "Flutuante" }, { value: false, label: "Largura total" }]
      current: BarSettings.floating
      onPicked: (v) => BarSettings.floating = v
    }
    SSlider {
      width: parent.width
      theme: sp.theme
      font: sp.font
      label: "Opacidade do fundo"
      from: 0.3; to: 1; step: 0.05
      value: BarSettings.opacity
      valueText: Math.round(BarSettings.opacity * 100) + "%"
      onMoved: (v) => BarSettings.opacity = v
    }
    SSlider {
      width: parent.width
      theme: sp.theme
      font: sp.font
      label: "Altura"
      from: 26; to: 48; step: 1
      value: BarSettings.barHeight
      valueText: BarSettings.innerHeight + " px"
      onMoved: (v) => BarSettings.barHeight = v
    }
    SSlider {
      width: parent.width
      theme: sp.theme
      font: sp.font
      label: "Tamanho da fonte e ícones"
      from: 0.8; to: 1.3; step: 0.05
      value: BarSettings.fontScale
      valueText: Math.round(BarSettings.fontScale * 100) + "%"
      onMoved: (v) => BarSettings.fontScale = v
    }

    // ---------- Modo flutuante (só aparece com "Flutuante") ----------
    Column {
      visible: BarSettings.floating
      width: parent.width
      spacing: 8
      topPadding: 4
      Rectangle { width: parent.width; height: 1; color: sp.theme.bgBorder }
      Text {
        text: "󰖲  Modo flutuante"
        color: sp.theme.textPrimary
        font.pixelSize: 12
        font.bold: true
        font.family: sp.font
      }
      SSlider {
        width: parent.width
        theme: sp.theme
        font: sp.font
        label: "Arredondamento"
        from: 0; to: 24; step: 1
        value: BarSettings.rounding
        valueText: BarSettings.rounding + " px"
        onMoved: (v) => BarSettings.rounding = v
      }
      SSlider {
        width: parent.width
        theme: sp.theme
        font: sp.font
        label: BarSettings.atBottom ? "Distância da base da tela" : "Distância do topo da tela"
        from: 0; to: 40; step: 1
        value: BarSettings.floatEdgeGap
        valueText: BarSettings.floatEdgeGap + " px"
        onMoved: (v) => BarSettings.floatEdgeGap = v
      }
      SSlider {
        width: parent.width
        theme: sp.theme
        font: sp.font
        label: "Distância das laterais"
        from: 0; to: 400; step: 2
        value: BarSettings.floatSideGap
        valueText: BarSettings.floatSideGap + " px"
        onMoved: (v) => BarSettings.floatSideGap = v
      }
    }
  }

  // ---------- Relógio ----------
  Column {
    visible: sp.tab === "clock"
    width: parent.width
    spacing: 8

    Rectangle {
      width: parent.width
      height: 40
      radius: 10
      color: sp.theme.bgSurface
      border.width: 1
      border.color: sp.theme.bgBorder
      Text {
        anchors.centerIn: parent
        text: Time.timeString + (Time.dateString !== "" ? "   " + Time.dateString : "")
        color: sp.theme.textPrimary
        font.pixelSize: 15
        font.bold: true
        font.family: sp.font
      }
    }
    Text { text: "Formato da hora"; color: sp.theme.textSecondary; font.pixelSize: 11; font.family: sp.font }
    SSegment {
      width: parent.width
      theme: sp.theme
      font: sp.font
      options: [{ value: true, label: "24 horas" }, { value: false, label: "12 horas (AM/PM)" }]
      current: BarSettings.clock24h
      onPicked: (v) => BarSettings.clock24h = v
    }
    SToggle {
      width: parent.width
      theme: sp.theme
      font: sp.font
      icon: "󰥔"
      iconColor: sp.theme.accentPrimary
      label: "Mostrar segundos"
      checked: BarSettings.clockSeconds
      onToggled: (v) => BarSettings.clockSeconds = v
    }
    Text { text: "Data"; color: sp.theme.textSecondary; font.pixelSize: 11; font.family: sp.font }
    Grid {
      width: parent.width
      columns: 2
      columnSpacing: 6
      rowSpacing: 6
      Repeater {
        model: Time.dateFormats
        BarButton {
          required property var modelData
          width: (sp.width - 6) / 2
          theme: sp.theme
          font: sp.font
          text: modelData.label
          highlighted: BarSettings.dateFormat === modelData.value
          onClicked: BarSettings.dateFormat = modelData.value
        }
      }
    }
  }

  // ---------- Pomodoro ----------
  Column {
    visible: sp.tab === "pomo"
    width: parent.width
    spacing: 4
    SStepper {
      width: parent.width; theme: sp.theme; font: sp.font
      label: "Foco"; suffix: " min"; from: 5; to: 120; step: 5
      value: BarSettings.pomoFocus
      onChanged2: (v) => BarSettings.pomoFocus = v
    }
    SStepper {
      width: parent.width; theme: sp.theme; font: sp.font
      label: "Pausa curta"; suffix: " min"; from: 1; to: 30
      value: BarSettings.pomoShort
      onChanged2: (v) => BarSettings.pomoShort = v
    }
    SStepper {
      width: parent.width; theme: sp.theme; font: sp.font
      label: "Pausa longa"; suffix: " min"; from: 5; to: 60; step: 5
      value: BarSettings.pomoLong
      onChanged2: (v) => BarSettings.pomoLong = v
    }
    SStepper {
      width: parent.width; theme: sp.theme; font: sp.font
      label: "Pausa longa a cada"; suffix: " ciclos"; from: 2; to: 8
      value: BarSettings.pomoLongEvery
      onChanged2: (v) => BarSettings.pomoLongEvery = v
    }
    Text {
      width: parent.width
      wrapMode: Text.WordWrap
      text: "Um timer já em andamento mantém o tempo atual; a mudança vale a partir da próxima fase."
      color: sp.theme.textMuted
      font.pixelSize: 10
      font.family: sp.font
    }
  }

  // ---------- Notificações ----------
  Column {
    visible: sp.tab === "notif"
    width: parent.width
    spacing: 8

    Text { text: "Posição na tela"; color: sp.theme.textSecondary; font.pixelSize: 11; font.family: sp.font }
    SSegment {
      width: parent.width
      theme: sp.theme
      font: sp.font
      options: [{ value: "top-left", label: "↖" }, { value: "top-center", label: "↑" }, { value: "top-right", label: "↗" },
                { value: "bottom-left", label: "↙" }, { value: "bottom-right", label: "↘" }]
      current: BarSettings.notifPosition
      onPicked: (v) => BarSettings.notifPosition = v
    }
    Text { text: "Em quais monitores"; color: sp.theme.textSecondary; font.pixelSize: 11; font.family: sp.font }
    SSegment {
      width: parent.width
      theme: sp.theme
      font: sp.font
      options: [{ value: true, label: "Todos" }, { value: false, label: "Só no focado" }]
      current: BarSettings.notifAllMonitors
      onPicked: (v) => BarSettings.notifAllMonitors = v
    }
    SStepper {
      width: parent.width; theme: sp.theme; font: sp.font
      label: "Tempo na tela"; suffix: " s"; from: 2; to: 30
      value: BarSettings.notifTimeout
      onChanged2: (v) => BarSettings.notifTimeout = v
    }
    SStepper {
      width: parent.width; theme: sp.theme; font: sp.font
      label: "Máximo na tela"; suffix: ""; from: 1; to: 8
      value: BarSettings.notifMaxVisible
      onChanged2: (v) => BarSettings.notifMaxVisible = v
    }
    SToggle {
      width: parent.width
      theme: sp.theme
      font: sp.font
      icon: "󰂞"
      iconColor: sp.theme.accentOrange
      label: "Som ao chegar"
      checked: BarSettings.notifSound
      onToggled: (v) => BarSettings.notifSound = v
    }
    SToggle {
      width: parent.width
      theme: sp.theme
      font: sp.font
      icon: "󰂛"
      iconColor: sp.theme.accentRed
      label: "Não perturbe (só as críticas aparecem)"
      checked: NotificationService.doNotDisturb
      onToggled: (v) => NotificationService.doNotDisturb = v
    }
    Text {
      width: parent.width
      wrapMode: Text.WordWrap
      text: "O tempo vale quando o app não define o dele. Críticas ficam até você fechar. Mouse em cima pausa o tempo."
      color: sp.theme.textMuted
      font.pixelSize: 10
      font.family: sp.font
    }
    BarButton {
      theme: sp.theme
      font: sp.font
      text: "󰂚 Enviar notificação de teste"
      onClicked: Quickshell.execDetached(["notify-send", "-a", "Quickshell", "-i", "preferences-desktop-notification",
                                          "-A", "ok=Legal", "Notificação de teste", "É assim que as notificações vão aparecer."])
    }
  }

  // ---------- Tema ----------
  Column {
    visible: sp.tab === "theme"
    width: parent.width
    spacing: 8

    Row {
      width: parent.width
      spacing: 6
      BarButton {
        theme: sp.theme; font: sp.font
        text: "\uf053"
        onClicked: sp.theme.setTheme((sp.theme.currentIndex - 1 + sp.theme.count) % sp.theme.count)
      }
      Rectangle {
        width: parent.width - 2 * 30 - 12
        height: 24
        radius: 8
        color: sp.theme.bgSurface
        border.width: 1
        border.color: sp.theme.bgBorder
        Text {
          anchors.centerIn: parent
          width: parent.width - 12
          horizontalAlignment: Text.AlignHCenter
          elide: Text.ElideRight
          text: sp.theme.wallpaperMode ? "Papel de parede" : (sp.theme.currentName + " · " + sp.theme.currentFamily)
          color: sp.theme.textPrimary
          font.pixelSize: 11
          font.bold: true
          font.family: sp.font
        }
      }
      BarButton {
        theme: sp.theme; font: sp.font
        text: "\uf054"
        onClicked: sp.theme.setTheme((sp.theme.currentIndex + 1) % sp.theme.count)
      }
    }

    ListView {
      id: themeList
      width: parent.width
      height: 210
      clip: true
      spacing: 2
      boundsBehavior: Flickable.StopAtBounds
      model: sp.theme.themes
      Component.onCompleted: positionViewAtIndex(sp.theme.currentIndex, ListView.Center)
      delegate: Rectangle {
        required property var modelData
        required property int index
        readonly property bool sel: !sp.theme.wallpaperMode && index === sp.theme.currentIndex
        width: themeList.width
        height: 26
        radius: 7
        color: sel ? Qt.rgba(sp.theme.accentPrimary.r, sp.theme.accentPrimary.g, sp.theme.accentPrimary.b, 0.22)
             : tArea.containsMouse ? sp.theme.bgHover : "transparent"
        Row {
          id: sw
          anchors.left: parent.left
          anchors.leftMargin: 6
          anchors.verticalCenter: parent.verticalCenter
          spacing: 2
          Repeater {
            model: [modelData.bgBase, modelData.accentPrimary, modelData.accentGreen, modelData.accentOrange, modelData.accentRed]
            Rectangle {
              required property var modelData
              width: 10; height: 14; radius: 3
              color: modelData
              border.width: 1
              border.color: Qt.rgba(1, 1, 1, 0.12)
            }
          }
        }
        Text {
          anchors.left: sw.right
          anchors.leftMargin: 8
          anchors.right: parent.right
          anchors.rightMargin: 6
          anchors.verticalCenter: parent.verticalCenter
          elide: Text.ElideRight
          text: modelData.name + "  ·  " + modelData.family
          color: sel ? sp.theme.textPrimary : sp.theme.textSecondary
          font.pixelSize: 11
          font.bold: sel
          font.family: sp.font
        }
        MouseArea {
          id: tArea
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: sp.theme.setTheme(index)
        }
      }
    }
    Row {
      spacing: 6
      BarButton {
        theme: sp.theme; font: sp.font
        visible: sp.theme.wallpaperFeatureEnabled
        text: "󰸉 Cores do papel de parede"
        highlighted: sp.theme.wallpaperMode
        onClicked: sp.theme.setWallpaperMode()
      }
      BarButton {
        theme: sp.theme; font: sp.font
        text: "\uf002 Seletor completo"
        onClicked: Quickshell.execDetached(["quickshell", "ipc", "call", "theme", "toggle"])
      }
    }
  }

  Rectangle { width: parent.width; height: 1; color: sp.theme.bgBorder }

  Item {
    width: parent.width
    height: 24
    BarButton {
      anchors.left: parent.left
      theme: sp.theme; font: sp.font
      text: "󰑐 Restaurar padrão"
      onClicked: BarSettings.reset()
    }
    Text {
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      text: "salvo automaticamente"
      color: sp.theme.textMuted
      font.pixelSize: 9
      font.family: sp.font
    }
  }
}
