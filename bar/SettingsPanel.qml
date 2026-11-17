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
  // Uma linha por item (ícone, nome, descrição e interruptor), em seções. Rola se passar da altura.
  // Pra adicionar um item: ponha { key, label, desc, ic, col } na seção certa de `sections`
  // (key = propriedade de BarSettings).
  Flickable {
    id: modFlick
    visible: sp.tab === "modules"
    width: parent.width
    height: Math.min(modCol.implicitHeight, 470)
    contentHeight: modCol.implicitHeight
    clip: true
    boundsBehavior: Flickable.StopAtBounds

    readonly property var sections: [
      { title: "Barra", items: [
        { key: "showClock", label: "Relógio", desc: "Hora e data; clique abre o calendário", ic: "\uf017", col: "accentPrimary" },
        { key: "showWorkspaces", label: "Workspaces", desc: "Os 5 workspaces deste monitor", ic: "\uf009", col: "accentPrimary" },
        { key: "showMedia", label: "Música", desc: "Faixa tocando; clique pausa, botão direito abre o mini player", ic: "\uf001", col: "accentGreen" },
        { key: "showTitle", label: "Título da janela", desc: "Nome da janela em foco, no centro", ic: "\uf2d0", col: "textSecondary" },
        { key: "showWeather", label: "Clima", desc: "Temperatura; clique abre a previsão", ic: "\ue302", col: "accentOrange" },
        { key: "showUpdates", label: "Atualizações", desc: "Pacotes do pacman e do AUR pra atualizar", ic: "󰏔", col: "accentOrange" },
        { key: "showTray", label: "Bandeja", desc: "Ícones dos apps em segundo plano", ic: "\uf0c9", col: "textSecondary" }
      ]},
      { title: "Papel de parede", items: [
        { key: "wallpickerEnabled", label: "Seletor de papel de parede", desc: "SUPER+SHIFT+P; pasta e monitor ficam no próprio seletor", ic: "󰸉", col: "accentPrimary" },
        { key: "wallpaperFollowTheme", label: "Tema segue o papel de parede", desc: "Gera as cores da barra pela imagem escolhida", ic: "󰏘", col: "accentOrange" }
      ]},
      { title: "Sistema", items: [
        { key: "showCpu", label: "CPU", desc: "Uso do processador; clique mostra os processos", ic: "\uf4bc", col: "accentCyan" },
        { key: "showRam", label: "RAM", desc: "Memória em uso; clique mostra os detalhes", ic: "\uefc5", col: "accentGreen" },
        { key: "showGpu", label: "GPU", desc: "Uso da placa de vídeo", ic: "󰢮", col: "accentPrimary" },
        { key: "showDisk", label: "Disco", desc: "Espaço usado no /", ic: "󰋊", col: "accentOrange" },
        { key: "showTemp", label: "Temperatura", desc: "Temperatura do processador", ic: "󰔏", col: "accentRed" },
        { key: "showNetwork", label: "Rede", desc: "Conexão atual; clique mostra os detalhes", ic: "󰈀", col: "accentGreen" },
        { key: "showVolume", label: "Volume", desc: "Volume do som; rolar ajusta", ic: "\uf028", col: "accentPrimary" },
        { key: "showMic", label: "Microfone", desc: "Clique liga/desliga o mudo", ic: "󰍬", col: "accentGreen" }
      ]},
      { title: "Pílula de rede", items: [
        { key: "netShowIcon", label: "Ícone", desc: "Muda com o estado: sem rede, Wi-Fi (força do sinal) ou cabo", ic: "󰈀", col: "accentGreen" },
        { key: "netShowName", label: "Nome da conexão", desc: "Nome do Wi-Fi ou da interface (ex.: enp3s0)", ic: "󰌘", col: "textSecondary" },
        { key: "netShowIp", label: "Endereço IP", desc: "IPv4 deste PC na rede", ic: "󰩟", col: "textSecondary" },
        { key: "netShowDown", label: "Download", desc: "Velocidade de recebimento ao vivo (↓)", ic: "󰇚", col: "accentGreen" },
        { key: "netShowUp", label: "Upload", desc: "Velocidade de envio ao vivo (↑)", ic: "󰕒", col: "accentPrimary" },
        { key: "netUnitFull", label: "Unidades completas", desc: "Ligado: “1.2 MB/s”; desligado: “1.2M” (mais curto)", ic: "󰆙", col: "textSecondary" }
      ], note: "Só com o Ícone ligado, ele sai da pílula e vai pro grupo de botões rápidos." },
      { title: "Área de transferência", items: [
        { key: "clipboardEnabled", label: "Histórico da área de transferência", desc: "SUPER+C; texto e imagens do clipse, com busca e fixados", ic: "󰅌", col: "accentPrimary" },
        { key: "clipboardAutoPaste", label: "Enter cola direto no app", desc: "Desligado: Enter só copia (aí é só dar Ctrl+V)", ic: "󰆒", col: "accentGreen" }
      ]},
      { title: "Ferramentas", items: [
        { key: "showPomodoro", label: "Pomodoro", desc: "Timer de foco e pausas", ic: "󰔛", col: "accentOrange" },
        { key: "showGameMode", label: "Modo jogo", desc: "Botão que desliga animações e efeitos", ic: "󰊗", col: "accentGreen" },
        { key: "showNotifications", label: "Notificações", desc: "Sino com o histórico; clique direito = Não perturbe", ic: "󰂚", col: "textPrimary" }
      ]},
      { title: "Overlay pra jogos", items: [
        { key: "gameOverlayEnabled", label: "Overlay pra jogos", desc: "SUPER+G; CPU, GPU, RAM e hora num canto, sem pegar clique", ic: "󰊴", col: "accentGreen" },
        { key: "gameOverlayAuto", label: "Mostrar com o modo jogo", desc: "Aparece e some junto com o modo jogo", ic: "󰓅", col: "accentOrange" }
      ], seg: { key: "gameOverlayCorner", options: [
        { value: "top-left", label: "↖" }, { value: "top-right", label: "↗" },
        { value: "bottom-left", label: "↙" }, { value: "bottom-right", label: "↘" }
      ] } },
      { title: "Bateria (notebook)", items: [
        { key: "showBattery", label: "Bateria", desc: "Porcentagem e tempo restante; só aparece se o PC tiver bateria", ic: "󰁹", col: "accentGreen" },
        { key: "batteryWarn", label: "Aviso de bateria baixa", desc: "Notificação em 20% e em 10%", ic: "󰂃", col: "accentRed" }
      ]},
      { title: "Layout das janelas", items: [
        { key: "showWsLayout", label: "Indicador na barra", desc: "Ícone do layout do workspace; clique troca, botão direito escolhe", ic: "󰕴", col: "accentPrimary" },
        { key: "wsLayoutName", label: "Nome no indicador", desc: "Mostra o nome curto (ESP, MES, ROL, UMA) ao lado do ícone", ic: "󰗊", col: "accentPrimary" },
        { key: "wsLayoutOsd", label: "Popup ao trocar o layout", desc: "Cartão rápido ao usar SUPER+TAB ou a barra", ic: "󰍹", col: "accentPrimary" },
        { key: "wsLayoutOsdOnWorkspace", label: "Popup ao mudar de workspace", desc: "Também quando o workspace novo tem outro layout", ic: "󰍺", col: "textSecondary" }
      ]},
      { title: "Teclado", items: [
        { key: "showLayout", label: "Layout do teclado", desc: "Indicador BR/US na barra; clique troca", ic: "\uf11c", col: "accentCyan" },
        { key: "layoutOsd", label: "Popup ao trocar o layout", desc: "Cartão rápido no meio da tela", ic: "󰌌", col: "accentCyan" }
      ]},
      { title: "Lançador de apps", items: [
        { key: "launcherEnabled", label: "Lançador de apps", desc: "SUPER+ESPAÇO; = calcula, > roda comando", ic: "󰀻", col: "accentPrimary" },
        { key: "launcherWindows", label: "Prefixo : pra janelas", desc: "Digite : pra buscar e pular pra uma janela aberta", ic: "", col: "accentGreen" },
        { key: "launcherAllDesktops", label: "Mostrar apps só do KDE/GNOME", desc: "Inclui os que pedem outra área de trabalho (OnlyShowIn), ex.: Info Center", ic: "󰀲", col: "accentOrange" }
      ]},
      { title: "Visão geral (Alt+Tab)", items: [
        { key: "overviewLive", label: "Miniaturas ao vivo", desc: "Mostra o conteúdo das janelas; desligado = só ícone e título", ic: "󰕰", col: "accentPrimary" }
      ]},
      { title: "Dock", items: [
        { key: "dockEnabled", label: "Dock", desc: "Barra de apps embaixo da tela (modo e tamanho em Aparência)", ic: "󰍜", col: "accentPrimary" },
        { key: "dockBothMonitors", label: "Dock nos dois monitores", desc: "Desligado: só no monitor principal (o da esquerda)", ic: "󰍺", col: "textSecondary" }
      ]},
      { title: "Central de controle", items: [
        { key: "controlCenter", label: "Ícone da central na barra", desc: "Só tira o botão \uf1de da barra; SUPER+N sempre abre a central", ic: "\uf1de", col: "accentPrimary" },
        { key: "ccHideCovered", label: "Ocultar o que está na central", desc: "Tira da barra volume, rede, microfone e modo jogo", ic: "󰘓", col: "textSecondary" }
      ]}
    ]

    Column {
      id: modCol
      width: modFlick.width - (modFlick.contentHeight > modFlick.height ? 8 : 0)
      spacing: 4
      Repeater {
        model: modFlick.sections
        Column {
          required property var modelData
          required property int index
          width: modCol.width
          spacing: 1
          Text {
            topPadding: index === 0 ? 0 : 6
            bottomPadding: 2
            text: modelData.title
            color: sp.theme.accentPrimary
            font.pixelSize: 11
            font.bold: true
            font.family: sp.font
          }
          Text {
            visible: !!modelData.note
            width: modCol.width
            leftPadding: 2
            bottomPadding: 2
            text: modelData.note || ""
            wrapMode: Text.WordWrap
            color: sp.theme.textMuted
            font.pixelSize: 10
            font.family: sp.font
          }
          Repeater {
            model: modelData.items
            SToggle {
              required property var modelData
              width: modCol.width
              theme: sp.theme
              font: sp.font
              icon: modelData.ic
              iconColor: sp.theme[modelData.col]
              label: modelData.label
              desc: modelData.desc
              checked: BarSettings[modelData.key]
              onToggled: (v) => BarSettings[modelData.key] = v
            }
          }
          // seção pode ter um seletor (seg: { key, options }), ex.: canto do overlay
          SSegment {
            visible: !!modelData.seg
            width: modCol.width
            theme: sp.theme
            font: sp.font
            options: modelData.seg ? modelData.seg.options : []
            current: modelData.seg ? BarSettings[modelData.seg.key] : ""
            onPicked: (v) => BarSettings[modelData.seg.key] = v
          }
        }
      }
    }
    // indicador de rolagem
    Rectangle {
      visible: modFlick.contentHeight > modFlick.height
      x: modFlick.width - 4
      y: modFlick.contentY + modFlick.height * (modFlick.contentY / modFlick.contentHeight)
      width: 3
      height: modFlick.height * (modFlick.height / modFlick.contentHeight)
      radius: 2
      color: sp.theme.bgBorder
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

    // ---------- Dock (só aparece com a dock ligada) ----------
    Column {
      visible: BarSettings.dockEnabled
      width: parent.width
      spacing: 8
      topPadding: 4
      Rectangle { width: parent.width; height: 1; color: sp.theme.bgBorder }
      Text { text: "󰍜  Dock"; color: sp.theme.textPrimary; font.pixelSize: 12; font.bold: true; font.family: sp.font }
      Text { text: "Ocultar"; color: sp.theme.textSecondary; font.pixelSize: 11; font.family: sp.font }
      SSegment {
        width: parent.width
        theme: sp.theme
        font: sp.font
        options: [{ value: "always", label: "Sempre visível" }, { value: "auto", label: "Janela encosta" }, { value: "hidden", label: "Sempre escondida" }]
        current: BarSettings.dockMode
        onPicked: (v) => BarSettings.dockMode = v
      }
      SSlider {
        width: parent.width
        theme: sp.theme
        font: sp.font
        label: "Tamanho dos ícones"
        from: 24; to: 64; step: 2
        value: BarSettings.dockIconSize
        valueText: BarSettings.dockIconSize + " px"
        onMoved: (v) => BarSettings.dockIconSize = v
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
