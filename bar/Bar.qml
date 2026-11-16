import Quickshell
import QtQuick
import QtQuick.Layouts
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Widgets
import Quickshell.Services.SystemTray
import Quickshell.Io
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire
Scope {
  id: root
  property var theme: DefaultTheme {}
  property string font: "JetBrains Mono Nerd Font"
  property bool barVisible: true
  signal popupRequested(string name)

  // MPRIS active player
  property var activePlayer: {
    const players = Mpris.players.values;
    if (!players || players.length === 0) return null;
    for (const p of players) {
      if (p.playbackState === MprisPlaybackState.Playing) return p;
    }
    return players[0];
  }

  IpcHandler {
    target: "bar"
    function toggle(): void { root.barVisible = !root.barVisible; }
    // e.g. `quickshell ipc call bar popup calendar` (calendar|volume|network|updates|weather)
    function popup(name: string): void { root.popupRequested(name); }
  }

  PwObjectTracker {
    objects: [Pipewire.defaultAudioSink]
  }

  // Brightness state
  property real brightnessValue: 0
  property real brightnessMax: 1

  FileView {
    id: brightnessFile
    path: ""
    watchChanges: true
    onFileChanged: brightnessReadProc.running = true
  }

  Process {
    id: brightnessReadProc
    command: ["brightnessctl", "get"]
    running: false
    stdout: StdioCollector {
      onStreamFinished: {
        const val = parseInt(text.trim());
        if (!isNaN(val) && root.brightnessMax > 0)
          root.brightnessValue = val / root.brightnessMax;
      }
    }
  }

  Process {
    id: brightnessSetProc
    running: false
  }

  Process {
    id: backlightDiscovery
    command: ["sh", "-c", "p=$(ls -d /sys/class/backlight/*/brightness 2>/dev/null | head -1); [ -n \"$p\" ] && echo \"$p\" && cat \"${p%brightness}max_brightness\""]
    running: true
    stdout: StdioCollector {
      onStreamFinished: {
        const lines = text.trim().split("\n");
        if (lines.length >= 2) {
          const max = parseInt(lines[1]);
          if (!isNaN(max) && max > 0) root.brightnessMax = max;
          brightnessFile.path = lines[0];
          brightnessReadProc.running = true;
        }
      }
    }
  }

  Variants {
    model: Quickshell.screens

    PanelWindow {
      id: barWin
      required property var modelData
      screen: modelData
      visible: root.barVisible

      // which popup is open on this screen: "", "calendar", "volume", "network", "updates", "weather"
      property string openPopup: ""
      function togglePopup(name) { openPopup = (openPopup === name) ? "" : name; }

      Connections {
        target: root
        function onPopupRequested(name) {
          const fm = Hyprland.focusedMonitor;
          if (!fm || fm.name === barWin.modelData.name) barWin.togglePopup(name);
        }
      }

      anchors {
        top: true
        left: true
        right: true
      }

      implicitHeight: 40
      color: "transparent"
      WlrLayershell.namespace: "quickshell-bar"
      // clicks in the transparent gap around the floating bar go to the windows below
      mask: Region { item: barBg }

      Rectangle {
        id: barBg
        anchors.fill: parent
        anchors.topMargin: 6
        anchors.leftMargin: 8
        anchors.rightMargin: 8
        radius: 14
        color: Qt.rgba(root.theme.bgBase.r, root.theme.bgBase.g, root.theme.bgBase.b, 0.85)
        border.width: 1
        border.color: Qt.rgba(root.theme.bgBorder.r, root.theme.bgBorder.g, root.theme.bgBorder.b, 0.9)
        Behavior on color { ColorAnimation { duration: 200 } }

      Item {
        anchors.fill: parent
        anchors.leftMargin: 6
        anchors.rightMargin: 6

        // Left section: Time + Workspaces + Now Playing
        Row {
          id: leftSection
          anchors.left: parent.left
          anchors.verticalCenter: parent.verticalCenter
          spacing: 8

          // Time (click: calendar)
          Pill {
            id: clockPill
            theme: root.theme
            hPadding: 8
            spacing: 8
            active: barWin.openPopup === "calendar"
            onClicked: barWin.togglePopup("calendar")

            Text {
              anchors.verticalCenter: parent.verticalCenter
              text: ""
              color: root.theme.accentPrimary
              font.pixelSize: 14
              font.family: root.font
            }
            Text {
              anchors.verticalCenter: parent.verticalCenter
              text: Time.timeString
              color: root.theme.textPrimary
              font.pixelSize: 12
              font.family: root.font
              font.bold: true
            }
            Text {
              anchors.verticalCenter: parent.verticalCenter
              text: Time.dateString
              color: root.theme.textSecondary
              font.pixelSize: 12
              font.family: root.font
            }
          }

          // Workspaces
          Row {
            spacing: 4

            Repeater {
              model: Hyprland.workspaces

              Rectangle {
                id: wsPill
                required property var modelData
                property bool urgentBlink: false

                Accessible.role: Accessible.Button
                Accessible.name: "Workspace " + modelData.id + (modelData.focused ? ", active" : "") + (modelData.urgent ? ", urgent" : "")

                width: modelData.focused ? 32 : 24
                height: 24
                radius: 12
                color: modelData.focused ? root.theme.accentPrimary :
                       modelData.urgent && urgentBlink ? root.theme.accentRed :
                       wsMouse.containsMouse ? Qt.tint(root.theme.bgSurface, Qt.rgba(root.theme.accentPrimary.r, root.theme.accentPrimary.g, root.theme.accentPrimary.b, 0.15)) :
                       root.theme.bgSurface
                border.width: 1
                border.color: modelData.focused ? root.theme.accentPrimary : root.theme.bgBorder

                Behavior on color { ColorAnimation { duration: 150 } }
                Behavior on border.color { ColorAnimation { duration: 150 } }
                Behavior on width { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

                SequentialAnimation {
                  loops: Animation.Infinite
                  running: wsPill.modelData.urgent && !wsPill.modelData.focused

                  PropertyAction { target: wsPill; property: "urgentBlink"; value: true }
                  PauseAnimation { duration: 500 }
                  PropertyAction { target: wsPill; property: "urgentBlink"; value: false }
                  PauseAnimation { duration: 500 }

                  onStopped: wsPill.urgentBlink = false
                }

                Text {
                  anchors.centerIn: parent
                  text: wsPill.modelData.id
                  color: wsPill.modelData.focused ? root.theme.bgBase : root.theme.textPrimary
                  font.pixelSize: 11
                  font.family: root.font
                  font.bold: wsPill.modelData.focused
                }

                MouseArea {
                  id: wsMouse
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onClicked: wsPill.modelData.activate()
                }
              }
            }
          }

          // Now Playing (left: play/pause, right: next, middle: previous)
          Pill {
            theme: root.theme
            hPadding: 8
            visible: root.activePlayer !== null

            Accessible.role: Accessible.Button
            Accessible.name: {
              if (!root.activePlayer) return "No media";
              const artist = root.activePlayer.trackArtist || "";
              const title = root.activePlayer.trackTitle || "";
              return "Now playing: " + (artist ? artist + " - " : "") + title;
            }

            onClicked: (mouse) => {
              if (!root.activePlayer) return;
              if (mouse.button === Qt.RightButton) { if (root.activePlayer.canGoNext) root.activePlayer.next(); }
              else if (mouse.button === Qt.MiddleButton) { if (root.activePlayer.canGoPrevious) root.activePlayer.previous(); }
              else root.activePlayer.togglePlaying();
            }

            Text {
              anchors.verticalCenter: parent.verticalCenter
              text: root.activePlayer && root.activePlayer.isPlaying ? "󰏤" : "󰐊"
              color: root.theme.accentPrimary
              font.pixelSize: 14
              font.family: root.font
            }

            Text {
              anchors.verticalCenter: parent.verticalCenter
              text: {
                if (!root.activePlayer) return "";
                const artist = root.activePlayer.trackArtist || "";
                const title = root.activePlayer.trackTitle || "";
                return artist ? artist + " - " + title : title;
              }
              color: root.theme.textPrimary
              font.pixelSize: 11
              font.family: root.font
              elide: Text.ElideRight
              width: Math.min(implicitWidth, 200)
            }
          }
        }

        // Center section: Window Title (truly centered in bar)
        Item {
          anchors.centerIn: parent
          height: parent.height
          width: Math.max(0, parent.width - 2 * Math.max(leftSection.width, rightSection.width) - 32)

          Text {
            Accessible.role: Accessible.StaticText
            Accessible.name: "Active window: " + text
            text: Hyprland.activeToplevel ? Hyprland.activeToplevel.title : ""
            color: root.theme.textPrimary
            font.pixelSize: 13
            font.family: root.font
            elide: Text.ElideRight
            width: Math.min(implicitWidth, parent.width)
            anchors.centerIn: parent
          }
        }

        // Right section
        Row {
          id: rightSection
          anchors.right: parent.right
          anchors.verticalCenter: parent.verticalCenter
          spacing: 8

          // Weather (hidden when offline)
          Pill {
            id: weatherPill
            theme: root.theme
            visible: SystemInfo.weatherAvailable
            active: barWin.openPopup === "weather"
            onClicked: barWin.togglePopup("weather")
            Accessible.role: Accessible.Button
            Accessible.name: "Clima: " + SystemInfo.weatherTemp + " " + SystemInfo.weatherDesc

            Text {
              anchors.verticalCenter: parent.verticalCenter
              text: SystemInfo.weatherIcon
              font.pixelSize: 12
            }
            Text {
              anchors.verticalCenter: parent.verticalCenter
              text: SystemInfo.weatherTemp
              color: root.theme.textPrimary
              font.pixelSize: 11
              font.family: root.font
            }
          }

          // Updates (left: list, right: check again)
          Pill {
            id: updatesPill
            theme: root.theme
            visible: SystemInfo.updatesChecked && (SystemInfo.totalUpdates > 0 || SystemInfo.updatesToolMissing)
            active: barWin.openPopup === "updates"
            onClicked: (mouse) => {
              if (mouse.button === Qt.RightButton) SystemInfo.refreshUpdates();
              else barWin.togglePopup("updates");
            }
            Accessible.role: Accessible.Button
            Accessible.name: "Atualizações: " + SystemInfo.totalUpdates

            Text {
              anchors.verticalCenter: parent.verticalCenter
              text: SystemInfo.updatesRunning ? "󰑓" : "󰏔"
              color: SystemInfo.totalUpdates > 50 ? root.theme.accentOrange : root.theme.accentCyan
              font.pixelSize: 14
              font.family: root.font
            }
            Text {
              anchors.verticalCenter: parent.verticalCenter
              text: SystemInfo.updatesToolMissing && SystemInfo.totalUpdates === 0 ? "?" : SystemInfo.totalUpdates
              color: root.theme.textPrimary
              font.pixelSize: 11
              font.family: root.font
            }
          }

          // Volume (left: popup, right/middle: mute, wheel: +-5%)
          Pill {
            id: volPill
            theme: root.theme
            hPadding: 6
            active: barWin.openPopup === "volume"

            Accessible.role: Accessible.Button
            Accessible.name: {
              const sink = Pipewire.defaultAudioSink;
              if (!sink || !sink.audio) return "Volume";
              if (sink.audio.muted) return "Volume: muted";
              return "Volume: " + Math.round(sink.audio.volume * 100) + "%";
            }

            onClicked: (mouse) => {
              if (mouse.button === Qt.LeftButton) { barWin.togglePopup("volume"); return; }
              const sink = Pipewire.defaultAudioSink;
              if (sink && sink.audio) sink.audio.muted = !sink.audio.muted;
            }
            onWheeled: (wheel) => {
              const sink = Pipewire.defaultAudioSink;
              if (!sink || !sink.audio) return;
              const delta = wheel.angleDelta.y > 0 ? 0.05 : -0.05;
              sink.audio.volume = Math.max(0, Math.min(1.5, sink.audio.volume + delta));
            }

            Text {
              anchors.verticalCenter: parent.verticalCenter
              text: {
                const sink = Pipewire.defaultAudioSink;
                if (!sink || !sink.audio || sink.audio.muted || sink.audio.volume <= 0) return "󰖁";
                if (sink.audio.volume < 0.33) return "󰕿";
                if (sink.audio.volume < 0.66) return "󰖀";
                return "󰕾";
              }
              color: {
                const sink = Pipewire.defaultAudioSink;
                if (!sink || !sink.audio || sink.audio.muted) return root.theme.textMuted;
                return root.theme.accentPrimary;
              }
              font.pixelSize: 14
              font.family: root.font
            }

            Text {
              anchors.verticalCenter: parent.verticalCenter
              text: {
                const sink = Pipewire.defaultAudioSink;
                if (!sink || !sink.audio) return "–";
                if (sink.audio.muted) return "Mute";
                return Math.round(sink.audio.volume * 100) + "%";
              }
              color: root.theme.textPrimary
              font.pixelSize: 11
              font.family: root.font
            }
          }

          // System Info
          Row {
            id: sysInfo
            spacing: 4

            // CPU
            Pill {
              theme: root.theme
              hPadding: 6
              interactive: false
              Accessible.role: Accessible.StaticText
              Accessible.name: "CPU: " + SystemInfo.cpuUsage

              Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "󰻠"
                color: root.theme.accentOrange
                font.pixelSize: 14
                font.family: root.font
              }
              Text {
                anchors.verticalCenter: parent.verticalCenter
                text: SystemInfo.cpuUsage
                color: root.theme.textPrimary
                font.pixelSize: 11
                font.family: root.font
              }
            }

            // RAM
            Pill {
              theme: root.theme
              hPadding: 6
              interactive: false
              Accessible.role: Accessible.StaticText
              Accessible.name: "RAM: " + SystemInfo.memoryUsage

              Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "󰍛"
                color: root.theme.accentOrange
                font.pixelSize: 14
                font.family: root.font
              }
              Text {
                anchors.verticalCenter: parent.verticalCenter
                text: SystemInfo.memoryUsage
                color: root.theme.textPrimary
                font.pixelSize: 11
                font.family: root.font
              }
            }

            // Disk (/)
            Pill {
              theme: root.theme
              hPadding: 6
              interactive: false
              visible: SystemInfo.diskUsage !== ""
              Accessible.role: Accessible.StaticText
              Accessible.name: "Disco: " + SystemInfo.diskDetail

              Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "󰋊"
                color: parseInt(SystemInfo.diskUsage) >= 90 ? root.theme.accentRed : root.theme.accentCyan
                font.pixelSize: 14
                font.family: root.font
              }
              Text {
                anchors.verticalCenter: parent.verticalCenter
                text: SystemInfo.diskUsage
                color: root.theme.textPrimary
                font.pixelSize: 11
                font.family: root.font
              }
            }

            // Network (click: details)
            Pill {
              id: netPill
              theme: root.theme
              hPadding: 6
              active: barWin.openPopup === "network"
              onClicked: barWin.togglePopup("network")
              Accessible.role: Accessible.Button
              Accessible.name: {
                if (SystemInfo.networkType === "ethernet") return "Network: Ethernet"
                if (SystemInfo.networkType === "wifi") return "Network: WiFi " + SystemInfo.networkInfo
                return "Network: Disconnected"
              }

              Text {
                anchors.verticalCenter: parent.verticalCenter
                text: {
                  if (SystemInfo.networkType === "ethernet") return "󰈀"
                  if (SystemInfo.networkType === "wifi") return "󰖩"
                  return "󰖪"
                }
                color: SystemInfo.networkType === "disconnected" ? root.theme.textMuted : root.theme.accentGreen
                font.pixelSize: 14
                font.family: root.font
              }
              Text {
                anchors.verticalCenter: parent.verticalCenter
                text: SystemInfo.networkInfo
                color: root.theme.textPrimary
                font.pixelSize: 11
                font.family: root.font
              }
            }

            // Temperature
            Pill {
              theme: root.theme
              hPadding: 6
              interactive: false
              Accessible.role: Accessible.StaticText
              Accessible.name: "Temperature: " + SystemInfo.temperature

              Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "󰔏"
                color: root.theme.accentRed
                font.pixelSize: 14
                font.family: root.font
              }
              Text {
                anchors.verticalCenter: parent.verticalCenter
                text: SystemInfo.temperature
                color: root.theme.textPrimary
                font.pixelSize: 11
                font.family: root.font
              }
            }
          }

          // System Tray
          // There's an issue that some tray not display correctly.
          // https://github.com/quickshell-mirror/quickshell/issues/26
          // https://github.com/quickshell-mirror/quickshell/pull/777
          Rectangle {
            implicitHeight: 24
            implicitWidth: trayIcons.implicitWidth + 6
            radius: 12
            color: root.theme.bgSurface
            border.width: 1
            border.color: root.theme.bgBorder
            visible: SystemTray.items.values.length > 0

            RowLayout {
              id: trayIcons
              anchors.centerIn: parent
              spacing: 2

              Repeater {
                model: SystemTray.items

                MouseArea {
                  id: trayDelegate
                  required property SystemTrayItem modelData

                  Accessible.role: Accessible.Button
                  Accessible.name: modelData.tooltipTitle || modelData.title || "System tray item"

                  Layout.preferredWidth: 24
                  Layout.preferredHeight: 24

                  acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton

                  onClicked: (mouse) => {
                    if (mouse.button === Qt.LeftButton) {
                      modelData.activate()
                    } else if (mouse.button === Qt.RightButton) {
                      if (modelData.hasMenu) {
                        menuAnchor.open()
                      }
                    } else if (mouse.button === Qt.MiddleButton) {
                      modelData.secondaryActivate()
                    }
                  }

                  IconImage {
                    anchors.centerIn: parent
                    source: trayDelegate.modelData.icon
                    implicitSize: 16
                  }

                  QsMenuAnchor {
                    id: menuAnchor
                    menu: trayDelegate.modelData.menu

                    anchor.window: trayDelegate.QsWindow.window
                    anchor.adjustment: PopupAdjustment.Flip
                    anchor.onAnchoring: {
                      const window = trayDelegate.QsWindow.window;
                      const widgetRect = window.contentItem.mapFromItem(
                        trayDelegate, 0, trayDelegate.height,
                        trayDelegate.width, trayDelegate.height);
                      menuAnchor.anchor.rect = widgetRect;
                    }
                  }
                }
              }
            }
          }
        }
      }
      }

      // ===================== Popups =====================

      // ---- Calendar ----
      BarPopup {
        id: calPopup
        theme: root.theme
        anchorItem: clockPill
        barWindow: barWin
        popupWidth: 280
        open: barWin.openPopup === "calendar"
        onCloseRequested: barWin.openPopup = ""

        property int viewMonth: 0
        property int viewYear: 2000
        readonly property int firstDow: new Date(viewYear, viewMonth, 1).getDay()
        readonly property int daysInMonth: new Date(viewYear, viewMonth + 1, 0).getDate()
        readonly property int rows: Math.ceil((firstDow + daysInMonth) / 7)

        function resetToToday() {
          viewMonth = Time.now.getMonth();
          viewYear = Time.now.getFullYear();
        }
        function shiftMonth(n) {
          let m = viewMonth + n, y = viewYear;
          while (m < 0) { m += 12; y--; }
          while (m > 11) { m -= 12; y++; }
          viewMonth = m; viewYear = y;
        }
        onOpenChanged: if (open) resetToToday()
        Component.onCompleted: resetToToday()

        Text {
          width: parent.width
          text: Time.longDateString
          color: root.theme.accentPrimary
          font.pixelSize: 12
          font.family: root.font
          font.bold: true
          horizontalAlignment: Text.AlignHCenter
          wrapMode: Text.WordWrap
        }

        Item {
          width: parent.width
          height: 26

          BarButton {
            theme: root.theme
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            text: "󰅁"
            onClicked: calPopup.shiftMonth(-1)
          }
          Text {
            anchors.centerIn: parent
            text: Time.monthsLong[calPopup.viewMonth] + " " + calPopup.viewYear
            color: root.theme.textPrimary
            font.pixelSize: 13
            font.family: root.font
            font.bold: true
            MouseArea {
              anchors.fill: parent
              cursorShape: Qt.PointingHandCursor
              onClicked: calPopup.resetToToday()
            }
          }
          BarButton {
            theme: root.theme
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            text: "󰅂"
            onClicked: calPopup.shiftMonth(1)
          }
        }

        Grid {
          id: calGrid
          columns: 7
          width: parent.width
          readonly property real cell: width / 7

          Repeater {
            model: ["dom", "seg", "ter", "qua", "qui", "sex", "sáb"]
            Text {
              required property var modelData
              width: calGrid.cell
              height: 22
              text: modelData
              horizontalAlignment: Text.AlignHCenter
              verticalAlignment: Text.AlignVCenter
              color: root.theme.textMuted
              font.pixelSize: 10
              font.family: root.font
            }
          }

          Repeater {
            model: calPopup.rows * 7
            Rectangle {
              required property int index
              readonly property int day: index - calPopup.firstDow + 1
              readonly property bool inMonth: day >= 1 && day <= calPopup.daysInMonth
              readonly property bool isToday: inMonth
                && calPopup.viewYear === Time.now.getFullYear()
                && calPopup.viewMonth === Time.now.getMonth()
                && day === Time.now.getDate()
              width: calGrid.cell
              height: 30
              radius: 8
              color: isToday ? root.theme.accentPrimary : "transparent"

              Text {
                anchors.centerIn: parent
                text: new Date(calPopup.viewYear, calPopup.viewMonth, parent.day).getDate()
                color: parent.isToday ? root.theme.bgBase
                     : parent.inMonth ? ((parent.index % 7 === 0) ? root.theme.accentRed : root.theme.textPrimary)
                     : root.theme.textMuted
                opacity: parent.inMonth ? 1 : 0.45
                font.pixelSize: 11
                font.family: root.font
                font.bold: parent.isToday
              }
            }
          }
        }

      }

      // ---- Volume ----
      BarPopup {
        id: volPopup
        theme: root.theme
        anchorItem: volPill
        barWindow: barWin
        popupWidth: 300
        open: barWin.openPopup === "volume"
        onCloseRequested: barWin.openPopup = ""

        readonly property var sink: Pipewire.defaultAudioSink
        readonly property bool hasAudio: sink !== null && sink.audio !== null
        readonly property var sinks: Pipewire.nodes.values.filter(n => n.isSink && !n.isStream && n.audio)

        Text {
          width: parent.width
          text: "Saída de áudio"
          color: root.theme.accentPrimary
          font.pixelSize: 12
          font.family: root.font
          font.bold: true
        }
        Text {
          width: parent.width
          text: volPopup.sink ? (volPopup.sink.description || volPopup.sink.nickname || volPopup.sink.name) : "Nenhum dispositivo"
          color: root.theme.textSecondary
          font.pixelSize: 11
          font.family: root.font
          elide: Text.ElideRight
        }

        Item {
          width: parent.width
          height: 26

          BarButton {
            id: muteBtn
            theme: root.theme
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            width: 30
            highlighted: volPopup.hasAudio && volPopup.sink.audio.muted
            text: (!volPopup.hasAudio || volPopup.sink.audio.muted) ? "󰖁" : "󰕾"
            onClicked: if (volPopup.hasAudio) volPopup.sink.audio.muted = !volPopup.sink.audio.muted
          }

          Item {
            id: slider
            anchors.left: muteBtn.right
            anchors.leftMargin: 10
            anchors.right: volPct.left
            anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            height: 20
            readonly property real value: volPopup.hasAudio ? Math.max(0, Math.min(1, volPopup.sink.audio.volume)) : 0
            readonly property bool muted: volPopup.hasAudio && volPopup.sink.audio.muted

            Rectangle {
              anchors.verticalCenter: parent.verticalCenter
              width: parent.width
              height: 6
              radius: 3
              color: root.theme.bgSurface
              border.width: 1
              border.color: root.theme.bgBorder
            }
            Rectangle {
              anchors.verticalCenter: parent.verticalCenter
              width: parent.width * slider.value
              height: 6
              radius: 3
              color: slider.muted ? root.theme.textMuted : root.theme.accentPrimary
              Behavior on width { enabled: !sliderMouse.pressed; NumberAnimation { duration: 90 } }
              Behavior on color { ColorAnimation { duration: 140 } }
            }
            Rectangle {
              x: parent.width * slider.value - width / 2
              anchors.verticalCenter: parent.verticalCenter
              width: sliderMouse.pressed || sliderMouse.containsMouse ? 16 : 13
              height: width
              radius: width / 2
              color: root.theme.textPrimary
              border.width: 2
              border.color: slider.muted ? root.theme.textMuted : root.theme.accentPrimary
              Behavior on x { enabled: !sliderMouse.pressed; NumberAnimation { duration: 90 } }
              Behavior on width { NumberAnimation { duration: 100 } }
            }
            MouseArea {
              id: sliderMouse
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              function setFrom(x) {
                if (!volPopup.hasAudio) return;
                volPopup.sink.audio.muted = false;
                volPopup.sink.audio.volume = Math.max(0, Math.min(1, x / width));
              }
              onPressed: (mouse) => setFrom(mouse.x)
              onPositionChanged: (mouse) => { if (pressed) setFrom(mouse.x); }
              onWheel: (wheel) => {
                if (!volPopup.hasAudio) return;
                const delta = wheel.angleDelta.y > 0 ? 0.05 : -0.05;
                volPopup.sink.audio.volume = Math.max(0, Math.min(1.5, volPopup.sink.audio.volume + delta));
              }
            }
          }

          Text {
            id: volPct
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            width: 40
            horizontalAlignment: Text.AlignRight
            text: volPopup.hasAudio ? Math.round(volPopup.sink.audio.volume * 100) + "%" : "–"
            color: root.theme.textPrimary
            font.pixelSize: 11
            font.family: root.font
          }
        }

        Text {
          width: parent.width
          visible: volPopup.sinks.length > 1
          text: "Dispositivos"
          color: root.theme.textMuted
          font.pixelSize: 10
          font.family: root.font
        }

        Column {
          width: parent.width
          spacing: 4
          visible: volPopup.sinks.length > 1

          Repeater {
            model: volPopup.sinks
            Rectangle {
              required property var modelData
              readonly property bool isDefault: volPopup.sink === modelData
              width: parent.width
              height: 26
              radius: 8
              color: isDefault ? Qt.tint(root.theme.bgSurface, Qt.rgba(root.theme.accentPrimary.r, root.theme.accentPrimary.g, root.theme.accentPrimary.b, 0.2))
                   : devMouse.containsMouse ? root.theme.bgSurface : "transparent"
              Behavior on color { ColorAnimation { duration: 120 } }

              Text {
                anchors.left: parent.left
                anchors.leftMargin: 8
                anchors.right: parent.right
                anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                text: (parent.isDefault ? "󰓃  " : "     ") + (parent.modelData.description || parent.modelData.nickname || parent.modelData.name)
                color: parent.isDefault ? root.theme.textPrimary : root.theme.textSecondary
                font.pixelSize: 11
                font.family: root.font
                elide: Text.ElideRight
              }
              MouseArea {
                id: devMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: Pipewire.preferredDefaultAudioSink = parent.modelData
              }
            }
          }
        }
      }

      // ---- Network ----
      BarPopup {
        id: netPopup
        theme: root.theme
        anchorItem: netPill
        barWindow: barWin
        popupWidth: 300
        open: barWin.openPopup === "network"
        onCloseRequested: barWin.openPopup = ""

        property var info: ({})
        property var wifi: []
        property bool loading: false

        onOpenChanged: if (open) { loading = true; netDetailProc.running = true; }

        function splitNm(line) {
          const out = [];
          let cur = "";
          for (let i = 0; i < line.length; i++) {
            const c = line[i];
            if (c === "\\" && i + 1 < line.length) { cur += line[i + 1]; i++; }
            else if (c === ":") { out.push(cur); cur = ""; }
            else cur += c;
          }
          out.push(cur);
          return out;
        }

        Process {
          id: netDetailProc
          running: false
          command: ["sh", "-c", "l=$(nmcli -t -f DEVICE,TYPE,STATE dev 2>/dev/null | grep ':ethernet:connected$' | head -1); [ -z \"$l\" ] && l=$(nmcli -t -f DEVICE,TYPE,STATE dev 2>/dev/null | grep ':wifi:connected$' | head -1); d=${l%%:*}; if [ -n \"$d\" ]; then echo \"DEV|$d\"; nmcli -t -f GENERAL.TYPE,GENERAL.CONNECTION,GENERAL.HWADDR,IP4.ADDRESS,IP4.GATEWAY,IP4.DNS,IP6.ADDRESS dev show \"$d\" 2>/dev/null | sed 's/:/|/'; fi; echo '@@WIFI'; nmcli -t -f IN-USE,SIGNAL,SECURITY,SSID dev wifi list 2>/dev/null; true"]
          stdout: StdioCollector {
            onStreamFinished: {
              const info = {}, wifi = [];
              let inWifi = false;
              const seen = {};
              for (const raw of text.split("\n")) {
                const line = raw.trim();
                if (!line) continue;
                if (line === "@@WIFI") { inWifi = true; continue; }
                if (!inWifi) {
                  const p = line.indexOf("|");
                  if (p < 0) continue;
                  const key = line.substring(0, p).replace(/\[\d+\]$/, "");
                  const val = line.substring(p + 1).replace(/\\:/g, ":");
                  if (!val || val === "--") continue;
                  if (info[key]) info[key] += ", " + val; else info[key] = val;
                } else {
                  const f = netPopup.splitNm(raw);
                  if (f.length < 4) continue;
                  const ssid = f.slice(3).join(":");
                  if (!ssid || seen[ssid]) continue;
                  seen[ssid] = true;
                  wifi.push({ inUse: f[0].trim() === "*", signal: parseInt(f[1]) || 0, secure: f[2] !== "" && f[2] !== "--", ssid: ssid });
                }
              }
              wifi.sort((a, b) => (b.inUse - a.inUse) || (b.signal - a.signal));
              netPopup.info = info;
              netPopup.wifi = wifi.slice(0, 8);
              netPopup.loading = false;
            }
          }
          onExited: netPopup.loading = false
        }

        Row {
          width: parent.width
          spacing: 8
          Text {
            anchors.verticalCenter: parent.verticalCenter
            text: SystemInfo.networkType === "ethernet" ? "󰈀" : SystemInfo.networkType === "wifi" ? "󰖩" : "󰖪"
            color: SystemInfo.networkType === "disconnected" ? root.theme.textMuted : root.theme.accentGreen
            font.pixelSize: 18
            font.family: root.font
          }
          Column {
            anchors.verticalCenter: parent.verticalCenter
            Text {
              text: netPopup.info["GENERAL.CONNECTION"] || (SystemInfo.networkType === "disconnected" ? "Desconectado" : SystemInfo.networkInfo)
              color: root.theme.textPrimary
              font.pixelSize: 12
              font.family: root.font
              font.bold: true
            }
            Text {
              text: {
                const t = netPopup.info["GENERAL.TYPE"] || SystemInfo.networkType;
                const name = t === "ethernet" ? "Cabo (Ethernet)" : t === "wifi" ? "Wi-Fi" : t;
                return name + (netPopup.info["DEV"] ? " · " + netPopup.info["DEV"] : "");
              }
              color: root.theme.textSecondary
              font.pixelSize: 10
              font.family: root.font
            }
          }
        }

        Column {
          width: parent.width
          spacing: 3
          Repeater {
            model: [
              ["IPv4", netPopup.info["IP4.ADDRESS"]],
              ["Gateway", netPopup.info["IP4.GATEWAY"]],
              ["DNS", netPopup.info["IP4.DNS"]],
              ["IPv6", netPopup.info["IP6.ADDRESS"] ? netPopup.info["IP6.ADDRESS"].split(", ")[0] : ""],
              ["MAC", netPopup.info["GENERAL.HWADDR"]]
            ].filter(r => r[1])
            Item {
              required property var modelData
              width: parent.width
              height: 16
              Text {
                text: parent.modelData[0]
                color: root.theme.textMuted
                font.pixelSize: 10
                font.family: root.font
              }
              Text {
                anchors.right: parent.right
                width: parent.width - 70
                horizontalAlignment: Text.AlignRight
                elide: Text.ElideLeft
                text: parent.modelData[1]
                color: root.theme.textPrimary
                font.pixelSize: 10
                font.family: root.font
              }
            }
          }
        }

        Rectangle { width: parent.width; height: 1; color: root.theme.bgBorder }

        Text {
          width: parent.width
          text: netPopup.loading ? "Redes Wi-Fi (carregando…)" : "Redes Wi-Fi"
          color: root.theme.textMuted
          font.pixelSize: 10
          font.family: root.font
        }
        Text {
          visible: !netPopup.loading && netPopup.wifi.length === 0
          width: parent.width
          text: "Nenhuma rede Wi-Fi encontrada"
          color: root.theme.textSecondary
          font.pixelSize: 11
          font.family: root.font
        }
        Column {
          width: parent.width
          spacing: 2
          Repeater {
            model: netPopup.wifi
            Item {
              required property var modelData
              width: parent.width
              height: 20
              Text {
                id: sigIcon
                anchors.verticalCenter: parent.verticalCenter
                text: parent.modelData.signal >= 75 ? "󰤨" : parent.modelData.signal >= 50 ? "󰤥" : parent.modelData.signal >= 25 ? "󰤢" : "󰤟"
                color: parent.modelData.inUse ? root.theme.accentGreen : root.theme.textSecondary
                font.pixelSize: 13
                font.family: root.font
              }
              Text {
                anchors.left: sigIcon.right
                anchors.leftMargin: 8
                anchors.right: lockIcon.left
                anchors.rightMargin: 6
                anchors.verticalCenter: parent.verticalCenter
                text: parent.modelData.ssid
                elide: Text.ElideRight
                color: parent.modelData.inUse ? root.theme.textPrimary : root.theme.textSecondary
                font.bold: parent.modelData.inUse
                font.pixelSize: 11
                font.family: root.font
              }
              Text {
                id: lockIcon
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: (parent.modelData.secure ? "󰌾 " : "") + parent.modelData.signal + "%"
                color: root.theme.textMuted
                font.pixelSize: 10
                font.family: root.font
              }
            }
          }
        }
      }

      // ---- Updates ----
      BarPopup {
        id: updPopup
        theme: root.theme
        anchorItem: updatesPill
        barWindow: barWin
        popupWidth: 340
        open: barWin.openPopup === "updates"
        onCloseRequested: barWin.openPopup = ""

        readonly property var entries: {
          const out = [];
          for (const l of SystemInfo.repoUpdateList) out.push({ line: l, aur: false });
          for (const l of SystemInfo.aurUpdateList) out.push({ line: l, aur: true });
          return out;
        }

        Text {
          width: parent.width
          text: "Atualizações disponíveis: " + SystemInfo.totalUpdates
          color: root.theme.accentPrimary
          font.pixelSize: 12
          font.family: root.font
          font.bold: true
        }
        Text {
          width: parent.width
          text: "pacman: " + SystemInfo.repoUpdates + (SystemInfo.aurHelper ? "   ·   AUR (" + SystemInfo.aurHelper + "): " + SystemInfo.aurUpdates : "")
          color: root.theme.textSecondary
          font.pixelSize: 10
          font.family: root.font
        }
        Text {
          visible: SystemInfo.updatesToolMissing
          width: parent.width
          wrapMode: Text.WordWrap
          text: "checkupdates não encontrado. Instale o pacote pacman-contrib para contar as atualizações do pacman."
          color: root.theme.accentOrange
          font.pixelSize: 10
          font.family: root.font
        }

        ListView {
          id: updList
          width: parent.width
          height: Math.min(contentHeight, 320)
          clip: true
          spacing: 1
          boundsBehavior: Flickable.StopAtBounds
          model: updPopup.entries
          delegate: Item {
            required property var modelData
            width: updList.width
            height: 18
            readonly property var parts: modelData.line.split(/\s+/)
            Text {
              anchors.left: parent.left
              anchors.right: verText.left
              anchors.rightMargin: 8
              anchors.verticalCenter: parent.verticalCenter
              text: (parent.modelData.aur ? "󰣇 " : "") + parent.parts[0]
              elide: Text.ElideRight
              color: parent.modelData.aur ? root.theme.accentCyan : root.theme.textPrimary
              font.pixelSize: 10
              font.family: root.font
            }
            Text {
              id: verText
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              text: parent.parts.length >= 4 ? parent.parts[3] : (parent.parts[1] || "")
              color: root.theme.textMuted
              font.pixelSize: 10
              font.family: root.font
            }
          }
        }

        Row {
          spacing: 8
          BarButton {
            theme: root.theme
            text: SystemInfo.updatesRunning ? "Verificando…" : "󰑓 Verificar agora"
            onClicked: SystemInfo.refreshUpdates()
          }
          Text {
            anchors.verticalCenter: parent.verticalCenter
            text: "atualize com: sudo pacman -Syu"
            color: root.theme.textMuted
            font.pixelSize: 10
            font.family: root.font
          }
        }
      }

      // ---- Weather ----
      BarPopup {
        id: weatherPopup
        theme: root.theme
        anchorItem: weatherPill
        barWindow: barWin
        popupWidth: 240
        open: barWin.openPopup === "weather"
        onCloseRequested: barWin.openPopup = ""

        Row {
          spacing: 10
          Text {
            anchors.verticalCenter: parent.verticalCenter
            text: SystemInfo.weatherIcon
            font.pixelSize: 26
          }
          Column {
            anchors.verticalCenter: parent.verticalCenter
            Text {
              text: SystemInfo.weatherTemp
              color: root.theme.textPrimary
              font.pixelSize: 16
              font.family: root.font
              font.bold: true
            }
            Text {
              width: 170
              wrapMode: Text.WordWrap
              text: SystemInfo.weatherDesc
              color: root.theme.textSecondary
              font.pixelSize: 11
              font.family: root.font
            }
          }
        }
        Text {
          width: parent.width
          text: "󰍎 " + SystemInfo.weatherLocation
          elide: Text.ElideRight
          color: root.theme.textMuted
          font.pixelSize: 10
          font.family: root.font
        }
      }
    }
  }
}
