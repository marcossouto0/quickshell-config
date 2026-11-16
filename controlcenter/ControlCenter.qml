// [cabeçalho] ControlCenter.qml — Central de controle: painel que desliza da direita.
// Em cima: botões grandes (Wi-Fi, Bluetooth, modo jogo, Não perturbe, microfone).
// Embaixo: volume e microfone, mini player, redes Wi-Fi, Bluetooth, tema e energia.
// Abre pelo botão  da barra, pelo atalho SUPER+N (binds.lua) ou por
// `quickshell ipc call controlcenter toggle | open | close`.
// Mesmo esquema dos popups da barra: camada overlay transparente em tela cheia, clique fora
// fecha, a faixa da barra continua clicável, teclado só "OnDemand" (o campo de senha
// recebe foco quando você clica nele; Esc fecha depois de clicar no painel).
// Menu ⚙ → Módulos → "Ícone da central na barra" (BarSettings.controlCenter) só tira o botão da barra;
// SUPER+N e `quickshell ipc call controlcenter toggle` abrem sempre.
// Depende de: bar/CCState, BarSettings, Config, GameMode, SystemInfo, NotificationService,
// Pipewire, Mpris, Quickshell.Bluetooth, Wifi.qml (nmcli). Usado em: shell.qml.
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Widgets
import Quickshell.Services.Pipewire
import Quickshell.Services.Mpris
import Quickshell.Bluetooth
import QtQuick
import "../bar"
import "../notifications"

Scope {
  id: root
  property var theme: DefaultTheme {}
  property string font: Config.font

  IpcHandler {
    target: "controlcenter"
    // funcionam sempre, mesmo com o ícone da central desligado nos Módulos
    function toggle(): void { CCState.toggle(""); }
    function open(): void { if (!CCState.open) CCState.toggle(""); }
    function close(): void { CCState.close(); }
  }

  PwObjectTracker { objects: [Pipewire.defaultAudioSink, Pipewire.defaultAudioSource] }

  Wifi { id: wifi; active: CCState.open }

  // player MPRIS: o que está tocando, senão o primeiro
  readonly property var player: {
    const ps = Mpris.players.values;
    if (!ps || ps.length === 0) return null;
    for (const p of ps) if (p.playbackState === MprisPlaybackState.Playing) return p;
    return ps[0];
  }
  readonly property var bt: Bluetooth.defaultAdapter
  readonly property var sink: Pipewire.defaultAudioSink
  readonly property var source: Pipewire.defaultAudioSource
  property string confirm: ""          // "reboot" | "poweroff" | "" — confirmação pendente

  function run(cmd) { CCState.close(); Quickshell.execDetached(cmd); }

  Variants {
    model: Quickshell.screens

    // janela criada só quando precisa (e destruída 5s depois de fechar) — libera RAM/GPU
    Scope {
      id: slot
      required property var modelData
      LazyHold { id: winHold; when: CCState.open && CCState.screenName === slot.modelData.name; delay: 5000 }
      LazyLoader {
        active: winHold.active
    PanelWindow {
      id: win
      readonly property var modelData: slot.modelData
      screen: modelData
      readonly property bool wanted: CCState.open && CCState.screenName === modelData.name
      property bool qsReady: false            // só anima depois de criada (a janela nasce ao abrir)
      Component.onCompleted: qsReady = true
      property real shown: wanted && qsReady ? 1 : 0
      Behavior on shown { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
      visible: wanted || shown > 0.01
      onWantedChanged: if (!wanted) { root.confirm = ""; pwField.text = ""; }

      color: "transparent"
      exclusionMode: ExclusionMode.Ignore
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.namespace: "quickshell-controlcenter"
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
      anchors { top: true; bottom: true; left: true; right: true }

      // a faixa da barra fica de fora (o botão  da barra fecha de novo)
      mask: Region {
        item: backdrop
        Region { item: barHole; intersection: Intersection.Subtract }
      }
      Item {
        id: barHole
        x: 0
        y: BarSettings.atBottom ? parent.height - height : 0
        width: parent.width
        height: BarSettings.windowHeight
      }

      Item {
        id: rootItem
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: { if (root.confirm !== "") root.confirm = ""; else CCState.close(); }

        MouseArea {
          id: backdrop
          anchors.fill: parent
          acceptedButtons: Qt.AllButtons
          onPressed: CCState.close()
        }

        Rectangle {
          id: panel
          readonly property int gap: 8
          width: 380
          y: (BarSettings.atBottom ? 0 : BarSettings.windowHeight) + gap
          height: parent.height - BarSettings.windowHeight - 2 * gap
          x: parent.width - (width + gap + BarSettings.sideGap) * win.shown
          opacity: win.shown
          radius: 18
          color: Qt.rgba(root.theme.bgBase.r, root.theme.bgBase.g, root.theme.bgBase.b, 0.96)
          border.width: 1
          border.color: root.theme.bgBorder
          clip: true

          // engole cliques dentro do painel (não fecha)
          MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onPressed: rootItem.forceActiveFocus() }

          Flickable {
            anchors.fill: parent
            anchors.margins: 14
            contentHeight: col.implicitHeight
            boundsBehavior: Flickable.StopAtBounds
            clip: true

            Column {
              id: col
              width: parent.width
              spacing: 12

              // ---------- cabeçalho ----------
              Item {
                width: parent.width
                height: 26
                Text {
                  anchors.left: parent.left
                  anchors.verticalCenter: parent.verticalCenter
                  text: "\uf1de  Central de controle"
                  color: root.theme.textPrimary
                  font.pixelSize: 14
                  font.bold: true
                  font.family: root.font
                }
                Rectangle {
                  anchors.right: parent.right
                  anchors.verticalCenter: parent.verticalCenter
                  width: 26; height: 26; radius: 13
                  color: xArea.containsMouse ? root.theme.bgHover : "transparent"
                  Text { anchors.centerIn: parent; text: "󰅖"; color: root.theme.textSecondary; font.pixelSize: 14; font.family: Config.iconFont }
                  MouseArea { id: xArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: CCState.close() }
                }
              }

              // ---------- botões grandes ----------
              Grid {
                width: parent.width
                columns: 2
                spacing: 8
                readonly property real cw: (width - spacing) / 2

                CCTile {
                  width: parent.cw; theme: root.theme
                  // mesmo ícone da barra (SystemInfo.networkIcon): sem rede / Wi-Fi com sinal / cabo
                  icon: wifi.hardware && !wifi.enabled && SystemInfo.networkType !== "ethernet" ? "󰖪" : SystemInfo.networkIcon
                  label: wifi.hardware ? "Wi-Fi" : "Rede"
                  sub: wifi.hardware ? (!wifi.enabled ? "Desligado" : (wifi.networks.find(n => n.inUse) || {}).ssid || "Sem conexão")
                                     : (SystemInfo.networkType === "ethernet" ? "Cabeada · " + SystemInfo.networkInfo : "Desconectado")
                  checked: wifi.hardware ? wifi.enabled : SystemInfo.networkType !== "disconnected"
                  available: wifi.hardware
                  onClicked: wifi.setEnabled(!wifi.enabled)
                }
                CCTile {
                  width: parent.cw; theme: root.theme
                  icon: root.bt && root.bt.enabled ? "󰂯" : "󰂲"
                  label: "Bluetooth"
                  sub: !root.bt ? "Sem adaptador" : !root.bt.enabled ? "Desligado"
                     : (root.bt.devices.values.filter(d => d.connected).map(d => d.name)[0] || "Ligado")
                  accent: root.theme.accentCyan
                  checked: root.bt !== null && root.bt.enabled
                  available: root.bt !== null
                  onClicked: root.bt.enabled = !root.bt.enabled
                }
                CCTile {
                  width: parent.cw; theme: root.theme
                  icon: "󰊗"
                  label: "Modo jogo"
                  sub: GameMode.busy ? "Aplicando..." : GameMode.enabled ? "Ligado" : "Desligado"
                  accent: root.theme.accentGreen
                  checked: GameMode.enabled
                  onClicked: GameMode.toggle()
                }
                CCTile {
                  width: parent.cw; theme: root.theme
                  icon: NotificationService.doNotDisturb ? "󰂛" : "󰂚"
                  label: "Não perturbe"
                  sub: NotificationService.doNotDisturb ? "Ligado" : (NotificationService.unread > 0 ? NotificationService.unread + " não lidas" : "Desligado")
                  accent: root.theme.accentRed
                  checked: NotificationService.doNotDisturb
                  onClicked: NotificationService.doNotDisturb = !NotificationService.doNotDisturb
                }
                CCTile {
                  width: parent.cw; theme: root.theme
                  readonly property bool ok: root.source !== null && root.source.audio !== null
                  icon: ok && !root.source.audio.muted ? "󰍬" : "󰍭"
                  label: "Microfone"
                  sub: !ok ? "Indisponível" : root.source.audio.muted ? "Mudo" : "Ativo"
                  accent: root.theme.accentGreen
                  checked: ok && !root.source.audio.muted
                  available: ok
                  onClicked: root.source.audio.muted = !root.source.audio.muted
                }
                // Botão livre pra atalhos: hoje é "Captura" (mesmo comando do SUPER+SHIFT+S).
                // Pra trocar a função: mude icon/label/sub e o comando em onClicked — root.run(cmd)
                // fecha a central e roda `cmd` (lista de argumentos; comandos ficam em bar/Config.qml).
                CCTile {
                  width: parent.cw; theme: root.theme
                  icon: "󰹑"
                  label: "Captura"
                  sub: "Print de área"
                  accent: root.theme.accentOrange
                  onClicked: root.run(Config.screenshotCommand)
                }
              }

              // ---------- som ----------
              Rectangle {
                width: parent.width
                height: sndCol.implicitHeight + 20
                radius: 14
                color: root.theme.bgSurface
                border.width: 1
                border.color: root.theme.bgBorder
                Column {
                  id: sndCol
                  anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                  anchors.margins: 10
                  spacing: 6
                  Repeater {
                    model: [
                      { node: root.sink, label: "Volume", on: "󰕾", off: "󰝟" },
                      { node: root.source, label: "Microfone", on: "󰍬", off: "󰍭" }
                    ]
                    Row {
                      required property var modelData
                      readonly property var a: modelData.node && modelData.node.audio ? modelData.node.audio : null
                      width: sndCol.width
                      spacing: 8
                      Rectangle {
                        anchors.bottom: parent.bottom
                        width: 30; height: 30; radius: 10
                        color: mArea.containsMouse ? root.theme.bgHover : "transparent"
                        Text {
                          anchors.centerIn: parent
                          text: parent.parent.a && !parent.parent.a.muted ? parent.parent.modelData.on : parent.parent.modelData.off
                          color: parent.parent.a && !parent.parent.a.muted ? root.theme.accentPrimary : root.theme.accentRed
                          font.pixelSize: 16
                          font.family: Config.iconFont
                        }
                        MouseArea { id: mArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                          onClicked: if (parent.parent.a) parent.parent.a.muted = !parent.parent.a.muted }
                      }
                      SSlider {
                        width: parent.width - 38
                        theme: root.theme
                        font: root.font
                        label: parent.modelData.label
                        enabled2: parent.a !== null
                        from: 0; to: 1; step: 0.02
                        value: parent.a ? Math.min(1, parent.a.volume) : 0
                        valueText: parent.a ? Math.round(parent.a.volume * 100) + "%" : "--"
                        onMoved: (v) => { if (parent.a) { parent.a.muted = false; parent.a.volume = v; } }
                      }
                    }
                  }
                }
              }

              // ---------- mini player ----------
              Rectangle {
                visible: root.player !== null
                width: parent.width
                height: 76
                radius: 14
                color: root.theme.bgSurface
                border.width: 1
                border.color: root.theme.bgBorder
                ClippingRectangle {
                  id: art
                  anchors.left: parent.left; anchors.leftMargin: 10
                  anchors.verticalCenter: parent.verticalCenter
                  width: 56; height: 56; radius: 10
                  color: root.theme.bgBase
                  Image {
                    anchors.fill: parent
                    fillMode: Image.PreserveAspectCrop
                    source: root.player ? (root.player.trackArtUrl || "") : ""
                    asynchronous: true
                    sourceSize.width: 112; sourceSize.height: 112
                  }
                }
                Column {
                  anchors.left: art.right; anchors.leftMargin: 10
                  anchors.right: ctl.left; anchors.rightMargin: 6
                  anchors.verticalCenter: parent.verticalCenter
                  spacing: 2
                  Text { width: parent.width; elide: Text.ElideRight; text: root.player ? (root.player.trackTitle || root.player.identity) : ""
                         color: root.theme.textPrimary; font.pixelSize: 12; font.bold: true; font.family: root.font }
                  Text { width: parent.width; elide: Text.ElideRight; text: root.player ? (root.player.trackArtist || "") : ""
                         color: root.theme.textSecondary; font.pixelSize: 11; font.family: root.font }
                }
                Row {
                  id: ctl
                  anchors.right: parent.right; anchors.rightMargin: 8
                  anchors.verticalCenter: parent.verticalCenter
                  spacing: 2
                  Repeater {
                    model: [
                      { icon: "󰒮", act: "prev" },
                      { icon: root.player && root.player.isPlaying ? "󰏤" : "󰐊", act: "play" },
                      { icon: "󰒭", act: "next" }
                    ]
                    Rectangle {
                      required property var modelData
                      width: 30; height: 30; radius: 15
                      color: pArea.containsMouse ? root.theme.bgHover : "transparent"
                      Text { anchors.centerIn: parent; text: parent.modelData.icon; color: root.theme.textPrimary; font.pixelSize: 16; font.family: Config.iconFont }
                      MouseArea {
                        id: pArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: {
                          const p = root.player; if (!p) return;
                          if (parent.modelData.act === "prev") p.previous();
                          else if (parent.modelData.act === "next") p.next();
                          else p.togglePlaying();
                        }
                      }
                    }
                  }
                }
              }

              // ---------- notificações (mesmo componente do popup do sino) ----------
              NotificationHistory {
                width: parent.width
                theme: root.theme
                font: root.font
                maxHeight: 260
              }

              // ---------- Wi-Fi ----------
              Column {
                visible: wifi.hardware && wifi.enabled
                width: parent.width
                spacing: 4
                Text { text: "󰖩  Redes Wi-Fi"; color: root.theme.textSecondary; font.pixelSize: 11; font.bold: true; font.family: root.font }
                Text { visible: wifi.error !== ""; width: parent.width; wrapMode: Text.Wrap; text: wifi.error
                       color: root.theme.accentRed; font.pixelSize: 10; font.family: root.font }
                Text { visible: wifi.networks.length === 0; text: "Procurando redes..."; color: root.theme.textMuted; font.pixelSize: 11; font.family: root.font }
                Repeater {
                  model: wifi.networks
                  Rectangle {
                    id: netRow
                    required property var modelData
                    // rede nova com senha: abre o campo de senha
                    readonly property bool asking: pwBox.ssid === modelData.ssid
                    width: col.width
                    height: asking ? 68 : 32
                    radius: 9
                    color: modelData.inUse ? Qt.rgba(root.theme.accentPrimary.r, root.theme.accentPrimary.g, root.theme.accentPrimary.b, 0.18)
                         : nArea.containsMouse ? root.theme.bgHover : "transparent"
                    Item {
                      width: parent.width; height: 32
                      Text {
                        id: sigIcon
                        anchors.left: parent.left; anchors.leftMargin: 8; anchors.verticalCenter: parent.verticalCenter
                        text: netRow.modelData.signal > 75 ? "󰤨" : netRow.modelData.signal > 50 ? "󰤥" : netRow.modelData.signal > 25 ? "󰤢" : "󰤟"
                        color: root.theme.accentPrimary; font.pixelSize: 14; font.family: Config.iconFont
                      }
                      Text {
                        anchors.left: sigIcon.right; anchors.leftMargin: 8; anchors.right: stat.left; anchors.rightMargin: 6
                        anchors.verticalCenter: parent.verticalCenter
                        elide: Text.ElideRight
                        text: netRow.modelData.ssid
                        color: root.theme.textPrimary; font.pixelSize: 11; font.bold: netRow.modelData.inUse; font.family: root.font
                      }
                      Text {
                        id: stat
                        anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter
                        text: wifi.busySsid === netRow.modelData.ssid ? "conectando..." : netRow.modelData.inUse ? "conectada"
                            : (netRow.modelData.secure ? "󰌾 " : "") + (netRow.modelData.known ? "salva" : "")
                        color: root.theme.textMuted; font.pixelSize: 10; font.family: root.font
                      }
                      MouseArea {
                        id: nArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: {
                          const n = netRow.modelData;
                          if (n.inUse) wifi.disconnect(n.ssid);
                          else if (n.secure && !n.known) { pwBox.ssid = n.ssid; pwField.text = ""; pwField.forceActiveFocus(); }
                          else wifi.connect(n.ssid, "");
                        }
                      }
                    }
                  }
                }
                // campo de senha (aparece embaixo da lista pra rede escolhida)
                Rectangle {
                  id: pwBox
                  property string ssid: ""
                  visible: ssid !== ""
                  width: parent.width
                  height: 36
                  radius: 9
                  color: root.theme.bgSurface
                  border.width: 1
                  border.color: pwField.activeFocus ? root.theme.accentPrimary : root.theme.bgBorder
                  TextInput {
                    id: pwField
                    anchors.left: parent.left; anchors.leftMargin: 10
                    anchors.right: goBtn.left; anchors.rightMargin: 6
                    anchors.verticalCenter: parent.verticalCenter
                    echoMode: TextInput.Password
                    color: root.theme.textPrimary
                    font.pixelSize: 12; font.family: root.font
                    clip: true
                    onAccepted: goBtn.go()
                    Keys.onEscapePressed: pwBox.ssid = ""
                    Text {
                      visible: pwField.text === ""
                      text: "Senha de " + pwBox.ssid
                      color: root.theme.textMuted; font.pixelSize: 11; font.family: root.font
                    }
                  }
                  Rectangle {
                    id: goBtn
                    function go() { if (pwField.text !== "") { wifi.connect(pwBox.ssid, pwField.text); pwField.text = ""; pwBox.ssid = ""; } }
                    anchors.right: parent.right; anchors.rightMargin: 4; anchors.verticalCenter: parent.verticalCenter
                    width: 78; height: 28; radius: 7
                    color: root.theme.accentPrimary
                    Text { anchors.centerIn: parent; text: "Conectar"; color: root.theme.bgBase; font.pixelSize: 11; font.bold: true; font.family: root.font }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: goBtn.go() }
                  }
                }
              }

              // ---------- Bluetooth ----------
              Column {
                visible: root.bt !== null && root.bt.enabled
                width: parent.width
                spacing: 4
                Item {
                  width: parent.width; height: 18
                  Text { text: "󰂯  Bluetooth"; color: root.theme.textSecondary; font.pixelSize: 11; font.bold: true; font.family: root.font }
                  Text {
                    anchors.right: parent.right
                    text: root.bt && root.bt.discovering ? "procurando... (parar)" : "procurar"
                    color: root.theme.accentPrimary; font.pixelSize: 10; font.family: root.font
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: if (root.bt) root.bt.discovering = !root.bt.discovering }
                  }
                }
                Text { visible: root.bt !== null && root.bt.devices.values.length === 0; text: "Nenhum dispositivo"; color: root.theme.textMuted; font.pixelSize: 11; font.family: root.font }
                Repeater {
                  model: root.bt ? root.bt.devices.values.slice().sort((a, b) => (b.connected - a.connected) || (b.paired - a.paired)).slice(0, 10) : []
                  Rectangle {
                    required property var modelData
                    width: col.width; height: 32; radius: 9
                    color: modelData.connected ? Qt.rgba(root.theme.accentCyan.r, root.theme.accentCyan.g, root.theme.accentCyan.b, 0.18)
                         : bArea.containsMouse ? root.theme.bgHover : "transparent"
                    Text {
                      id: bIcon
                      anchors.left: parent.left; anchors.leftMargin: 8; anchors.verticalCenter: parent.verticalCenter
                      text: "󰂱"; color: root.theme.accentCyan; font.pixelSize: 14; font.family: Config.iconFont
                    }
                    Text {
                      anchors.left: bIcon.right; anchors.leftMargin: 8; anchors.right: bStat.left; anchors.rightMargin: 6
                      anchors.verticalCenter: parent.verticalCenter
                      elide: Text.ElideRight
                      text: parent.modelData.name || parent.modelData.deviceName || parent.modelData.address
                      color: root.theme.textPrimary; font.pixelSize: 11; font.family: root.font
                    }
                    Text {
                      id: bStat
                      anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter
                      text: (parent.modelData.batteryAvailable ? Math.round(parent.modelData.battery * 100) + "%  " : "")
                          + (parent.modelData.connected ? "desconectar" : "conectar")
                      color: root.theme.textMuted; font.pixelSize: 10; font.family: root.font
                    }
                    MouseArea {
                      id: bArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                      onClicked: { const d = parent.modelData; if (d.connected) d.disconnect(); else d.connect(); }
                    }
                  }
                }
              }

              // ---------- tema ----------
              Column {
                width: parent.width
                spacing: 4
                Text { text: "󰏘  Tema"; color: root.theme.textSecondary; font.pixelSize: 11; font.bold: true; font.family: root.font }
                Row {
                  width: parent.width
                  spacing: 6
                  BarButton { theme: root.theme; font: root.font; text: "\uf053"
                    onClicked: root.theme.setTheme((root.theme.currentIndex - 1 + root.theme.count) % root.theme.count) }
                  Rectangle {
                    width: parent.width - 2 * 30 - 12
                    height: 24; radius: 8
                    color: root.theme.bgSurface
                    border.width: 1; border.color: root.theme.bgBorder
                    Row {
                      anchors.centerIn: parent
                      spacing: 6
                      Row {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 2
                        Repeater {
                          model: [root.theme.accentPrimary, root.theme.accentGreen, root.theme.accentOrange, root.theme.accentRed]
                          Rectangle { required property var modelData; width: 8; height: 12; radius: 2; color: modelData }
                        }
                      }
                      Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.theme.wallpaperMode ? "Papel de parede" : (root.theme.currentName + " · " + root.theme.currentFamily)
                        color: root.theme.textPrimary; font.pixelSize: 11; font.bold: true; font.family: root.font
                      }
                    }
                  }
                  BarButton { theme: root.theme; font: root.font; text: "\uf054"
                    onClicked: root.theme.setTheme((root.theme.currentIndex + 1) % root.theme.count) }
                }
              }

              // ---------- energia ----------
              Row {
                width: parent.width
                spacing: 8
                Repeater {
                  model: [
                    { icon: "󰌾", label: "Bloquear", act: "lock", color: root.theme.accentPrimary },
                    { icon: "󰍃", label: "Sair", act: "logout", color: root.theme.accentOrange },
                    { icon: "󰜉", label: "Reiniciar", act: "reboot", color: root.theme.accentCyan },
                    { icon: "󰐥", label: "Desligar", act: "poweroff", color: root.theme.accentRed }
                  ]
                  Rectangle {
                    required property var modelData
                    width: (col.width - 3 * 8) / 4
                    height: 54; radius: 12
                    color: pwrArea.containsMouse ? Qt.rgba(modelData.color.r, modelData.color.g, modelData.color.b, 0.2) : root.theme.bgSurface
                    border.width: 1; border.color: root.theme.bgBorder
                    Column {
                      anchors.centerIn: parent
                      spacing: 3
                      Text { anchors.horizontalCenter: parent.horizontalCenter; text: parent.parent.modelData.icon; color: parent.parent.modelData.color; font.pixelSize: 17; font.family: Config.iconFont }
                      Text { anchors.horizontalCenter: parent.horizontalCenter; text: parent.parent.modelData.label; color: root.theme.textSecondary; font.pixelSize: 10; font.family: root.font }
                    }
                    MouseArea {
                      id: pwrArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                      onClicked: {
                        const a = parent.modelData.act;
                        if (a === "lock") root.run(Config.lockCommand);
                        else if (a === "logout") root.run(Config.logoutCommand);
                        else root.confirm = a;      // reiniciar/desligar pedem confirmação
                      }
                    }
                  }
                }
              }
            }
          }

          // ---------- confirmação (reiniciar / desligar) ----------
          Rectangle {
            anchors.fill: parent
            visible: root.confirm !== ""
            radius: parent.radius
            color: Qt.rgba(root.theme.bgBase.r, root.theme.bgBase.g, root.theme.bgBase.b, 0.92)
            MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }
            Column {
              anchors.centerIn: parent
              spacing: 14
              Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.confirm === "reboot" ? "󰜉" : "󰐥"
                color: root.confirm === "reboot" ? root.theme.accentCyan : root.theme.accentRed
                font.pixelSize: 40; font.family: Config.iconFont
              }
              Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.confirm === "reboot" ? "Reiniciar o computador agora?" : "Desligar o computador agora?"
                color: root.theme.textPrimary; font.pixelSize: 13; font.bold: true; font.family: root.font
              }
              Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 10
                Rectangle {
                  width: 110; height: 34; radius: 10
                  color: cArea.containsMouse ? root.theme.bgHover : root.theme.bgSurface
                  border.width: 1; border.color: root.theme.bgBorder
                  Text { anchors.centerIn: parent; text: "Cancelar"; color: root.theme.textPrimary; font.pixelSize: 12; font.family: root.font }
                  MouseArea { id: cArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.confirm = "" }
                }
                Rectangle {
                  width: 110; height: 34; radius: 10
                  color: root.confirm === "reboot" ? root.theme.accentCyan : root.theme.accentRed
                  Text { anchors.centerIn: parent; text: root.confirm === "reboot" ? "Reiniciar" : "Desligar"; color: root.theme.bgBase; font.pixelSize: 12; font.bold: true; font.family: root.font }
                  MouseArea {
                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                    onClicked: { const a = root.confirm; root.confirm = ""; root.run(a === "reboot" ? Config.rebootCommand : Config.poweroffCommand); }
                  }
                }
              }
            }
          }
        }
      }
    }
      }
    }
  }
}
