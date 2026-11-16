// [cabeçalho] NotificationPopup.qml — Cartões de notificação na tela.
// Cada cartão: ícone e nome do app, "há 2 min", título, texto (com markup; "mostrar mais"
// quando é longo), imagem (se o app mandar), botões de ação, X pra fechar e uma barrinha
// de tempo que pausa com o mouse em cima. Crítica fica até fechar e tem destaque vermelho.
// Clique no cartão = ação padrão do app (ou fecha). Botão direito = fecha.
// Passou de BarSettings.notifMaxVisible: aparece um "+N" (abre o histórico na barra).
// Posição/monitores/tempo: menu ⚙ → Notificações (BarSettings.notif*).
// IPC: `quickshell ipc call notifications dismiss_all | dnd_toggle | history`. Usado em: shell.qml.

import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.Notifications
import QtQuick
import "../bar"

Scope {
    id: root
    property var theme: DefaultTheme {}
    property string font: Config.font

    readonly property string pos: BarSettings.notifPosition
    readonly property bool atTop: pos.startsWith("top")
    readonly property bool onLeft: pos.endsWith("left")
    readonly property bool onRight: pos.endsWith("right")
    readonly property var visibleList: NotificationService.notifications.slice(0, Math.max(1, BarSettings.notifMaxVisible))
    readonly property int hiddenCount: Math.max(0, NotificationService.notifications.length - visibleList.length)

    IpcHandler {
        target: "notifications"
        function dismiss_all(): void { NotificationService.dismissAll(); }
        function dnd_toggle(): void { NotificationService.doNotDisturb = !NotificationService.doNotDisturb; }
        function history(): void { Quickshell.execDetached(["quickshell", "ipc", "call", "bar", "popup", "notifications"]); }
    }

    Variants {
        model: Quickshell.screens

        // janela criada só quando precisa (e destruída 3s depois de fechar) — libera RAM/GPU
        Scope {
          id: slot
          required property var modelData
          LazyHold { id: winHold; when: (BarSettings.notifAllMonitors || !Hyprland.focusedMonitor || Hyprland.focusedMonitor.name === slot.modelData.name) && NotificationService.notifications.length > 0; delay: 3000 }
          LazyLoader {
            active: winHold.active
        PanelWindow {
            id: win
            readonly property var modelData: slot.modelData
            screen: modelData
            readonly property bool onThisScreen: BarSettings.notifAllMonitors || !Hyprland.focusedMonitor
                                                 || Hyprland.focusedMonitor.name === modelData.name
            visible: onThisScreen && NotificationService.notifications.length > 0
            focusable: false
            color: "transparent"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            WlrLayershell.namespace: "quickshell-notifications"
            exclusionMode: ExclusionMode.Ignore

            // top-center/bottom-center: sem âncora lateral = centralizado
            anchors { top: root.atTop; bottom: !root.atTop; left: root.onLeft; right: root.onRight }
            // não cobre a barra quando ela está do mesmo lado
            margins.top: root.atTop ? (BarSettings.atBottom ? 0 : BarSettings.windowHeight) + 6 : 0
            margins.bottom: !root.atTop ? (BarSettings.atBottom ? BarSettings.windowHeight : 0) + 6 : 0
            margins.left: root.onLeft ? 8 : 0
            margins.right: root.onRight ? 8 : 0

            implicitWidth: 392
            implicitHeight: Math.max(1, stack.implicitHeight + 8)

            Column {
                id: stack
                x: 6
                y: root.atTop ? 2 : parent.height - height - 2
                width: 380
                spacing: 8

                // embaixo da tela a mais nova fica mais perto da borda
                Repeater {
                    model: ScriptModel {
                        values: root.atTop ? root.visibleList : root.visibleList.slice().reverse()
                        objectProp: "seqId"
                    }
                    NotificationCard {
                        required property var modelData
                        n: modelData
                        theme: root.theme
                        font: root.font
                        width: stack.width
                        slideFrom: root.onLeft ? -1 : 1
                    }
                }

                // "+N" quando passa do limite
                Rectangle {
                    visible: root.hiddenCount > 0
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: moreRow.implicitWidth + 24
                    height: 28
                    radius: 14
                    color: root.theme.bgBase
                    border.width: 1
                    border.color: root.theme.bgBorder
                    Row {
                        id: moreRow
                        anchors.centerIn: parent
                        spacing: 12
                        Text {
                            text: "+" + root.hiddenCount + (root.hiddenCount === 1 ? " notificação" : " notificações")
                            color: root.theme.textPrimary
                            font.pixelSize: 11
                            font.bold: true
                            font.family: root.font
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                onClicked: Quickshell.execDetached(["quickshell", "ipc", "call", "bar", "popup", "notifications"]) }
                        }
                        Text {
                            text: "limpar"
                            color: root.theme.accentRed
                            font.pixelSize: 11
                            font.family: root.font
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: NotificationService.dismissAll() }
                        }
                    }
                }
            }
        }
          }
        }
    }
}
