// [cabeçalho] NotificationHistory.qml — Histórico de notificações agrupado por app.
// Cabeçalho com Não perturbe e "Limpar tudo"; cada app é um grupo que abre/fecha (clique no
// nome), com X pra limpar o grupo e X em cada notificação. Altura máxima = `maxHeight` (rola).
// Usado em: bar/Bar.qml (popup do sino) e controlcenter/ControlCenter.qml.

import Quickshell
import Quickshell.Widgets
import Quickshell.Services.Notifications
import QtQuick
import "../bar"

Column {
    id: h
    property var theme
    property string font: Config.font
    property real maxHeight: 420
    property bool showHeader: true
    property var collapsed: ({})        // app → true quando o grupo está fechado
    spacing: 8

    function toggleGroup(app) { const c = Object.assign({}, collapsed); c[app] = !c[app]; collapsed = c; }

    // ---------- cabeçalho ----------
    Item {
        visible: h.showHeader
        width: parent.width
        height: 26
        Text {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            text: "󰂚  Notificações" + (NotificationService.history.length > 0 ? "  (" + NotificationService.history.length + ")" : "")
            color: h.theme.textPrimary
            font.pixelSize: 12
            font.bold: true
            font.family: h.font
        }
        Row {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6
            // Não perturbe
            Rectangle {
                width: dndRow.implicitWidth + 16; height: 24; radius: 12
                color: NotificationService.doNotDisturb ? Qt.rgba(h.theme.accentRed.r, h.theme.accentRed.g, h.theme.accentRed.b, 0.22)
                     : dndArea.containsMouse ? h.theme.bgHover : h.theme.bgSurface
                border.width: 1
                border.color: NotificationService.doNotDisturb ? h.theme.accentRed : h.theme.bgBorder
                Row {
                    id: dndRow
                    anchors.centerIn: parent
                    spacing: 5
                    Text { text: NotificationService.doNotDisturb ? "󰂛" : "󰂚"; color: NotificationService.doNotDisturb ? h.theme.accentRed : h.theme.textSecondary; font.pixelSize: 12; font.family: Config.iconFont }
                    Text { text: "Não perturbe"; color: h.theme.textPrimary; font.pixelSize: 10; font.family: h.font }
                }
                MouseArea { id: dndArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: NotificationService.doNotDisturb = !NotificationService.doNotDisturb }
            }
            Rectangle {
                visible: NotificationService.history.length > 0
                width: clrText.implicitWidth + 16; height: 24; radius: 12
                color: clrArea.containsMouse ? Qt.rgba(h.theme.accentRed.r, h.theme.accentRed.g, h.theme.accentRed.b, 0.2) : h.theme.bgSurface
                border.width: 1; border.color: h.theme.bgBorder
                Text { id: clrText; anchors.centerIn: parent; text: "Limpar tudo"; color: h.theme.textPrimary; font.pixelSize: 10; font.family: h.font }
                MouseArea { id: clrArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: { NotificationService.clearHistory(); NotificationService.dismissAll(); } }
            }
        }
    }

    Text {
        visible: NotificationService.history.length === 0
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        topPadding: 10; bottomPadding: 10
        text: NotificationService.doNotDisturb ? "Nada por aqui · Não perturbe ligado" : "Nenhuma notificação"
        color: h.theme.textMuted
        font.pixelSize: 11
        font.family: h.font
    }

    Flickable {
        visible: NotificationService.history.length > 0
        width: parent.width
        height: Math.min(groupsCol.implicitHeight, h.maxHeight)
        contentHeight: groupsCol.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: groupsCol
            width: parent.width
            spacing: 8

            Repeater {
                model: NotificationService.groups
                Rectangle {
                    id: grp
                    required property var modelData
                    readonly property bool open: !h.collapsed[modelData.app]
                    width: groupsCol.width
                    height: gCol.implicitHeight + 12
                    radius: 12
                    color: h.theme.bgSurface
                    border.width: 1
                    border.color: h.theme.bgBorder

                    Column {
                        id: gCol
                        anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                        anchors.margins: 6
                        spacing: 4

                        // cabeçalho do grupo
                        Item {
                            width: parent.width
                            height: 24
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: h.toggleGroup(grp.modelData.app) }
                            Text {
                                id: chev
                                anchors.left: parent.left; anchors.leftMargin: 4
                                anchors.verticalCenter: parent.verticalCenter
                                text: grp.open ? "󰅀" : "󰅂"
                                color: h.theme.textMuted; font.pixelSize: 12; font.family: Config.iconFont
                            }
                            IconImage {
                                id: gIcon
                                anchors.left: chev.right; anchors.leftMargin: 6
                                anchors.verticalCenter: parent.verticalCenter
                                implicitSize: 16
                                visible: source !== ""
                                source: NotificationService.iconSource(grp.modelData.icon, grp.modelData.app)
                            }
                            Text {
                                anchors.left: gIcon.visible ? gIcon.right : chev.right; anchors.leftMargin: 6
                                anchors.right: gX.left; anchors.rightMargin: 6
                                anchors.verticalCenter: parent.verticalCenter
                                elide: Text.ElideRight
                                text: grp.modelData.app + "  ·  " + grp.modelData.items.length
                                color: h.theme.accentPrimary; font.pixelSize: 11; font.bold: true; font.family: h.font
                            }
                            Text {
                                id: gX
                                anchors.right: parent.right; anchors.rightMargin: 4
                                anchors.verticalCenter: parent.verticalCenter
                                text: "󰅖"
                                color: gxArea.containsMouse ? h.theme.accentRed : h.theme.textMuted
                                font.pixelSize: 12; font.family: Config.iconFont
                                MouseArea { id: gxArea; anchors.fill: parent; anchors.margins: -4; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: NotificationService.clearApp(grp.modelData.app) }
                            }
                        }

                        // notificações do grupo (fechado: só a mais recente)
                        Repeater {
                            model: grp.open ? grp.modelData.items : grp.modelData.items.slice(0, 1)
                            Rectangle {
                                id: it
                                required property var modelData
                                width: gCol.width
                                height: itCol.implicitHeight + 12
                                radius: 8
                                color: itArea.containsMouse ? h.theme.bgHover : "transparent"
                                MouseArea { id: itArea; anchors.fill: parent; hoverEnabled: true }
                                Rectangle {
                                    visible: it.modelData.urgency === NotificationUrgency.Critical
                                    width: 2; radius: 1; color: h.theme.accentRed
                                    anchors.left: parent.left; anchors.top: parent.top; anchors.bottom: parent.bottom; anchors.margins: 6
                                }
                                Column {
                                    id: itCol
                                    anchors.left: parent.left; anchors.leftMargin: 12
                                    anchors.right: itX.left; anchors.rightMargin: 6
                                    anchors.top: parent.top; anchors.topMargin: 6
                                    spacing: 2
                                    Item {
                                        width: parent.width; height: sumT.implicitHeight
                                        Text {
                                            id: sumT
                                            anchors.left: parent.left; anchors.right: timeT.left; anchors.rightMargin: 6
                                            elide: Text.ElideRight
                                            text: it.modelData.summary || it.modelData.app
                                            color: h.theme.textPrimary; font.pixelSize: 11; font.bold: true; font.family: h.font
                                        }
                                        Text {
                                            id: timeT
                                            anchors.right: parent.right
                                            text: NotificationService.relTime(it.modelData.time)
                                            color: h.theme.textMuted; font.pixelSize: 9; font.family: h.font
                                        }
                                    }
                                    Text {
                                        width: parent.width
                                        visible: text !== ""
                                        text: it.modelData.body
                                        wrapMode: Text.Wrap
                                        maximumLineCount: 3
                                        elide: Text.ElideRight
                                        color: h.theme.textSecondary; font.pixelSize: 10; font.family: h.font
                                    }
                                }
                                Text {
                                    id: itX
                                    anchors.right: parent.right; anchors.rightMargin: 8
                                    anchors.top: parent.top; anchors.topMargin: 6
                                    text: "󰅖"
                                    opacity: itArea.containsMouse || ixArea.containsMouse ? 1 : 0.4
                                    color: ixArea.containsMouse ? h.theme.accentRed : h.theme.textMuted
                                    font.pixelSize: 11; font.family: Config.iconFont
                                    MouseArea { id: ixArea; anchors.fill: parent; anchors.margins: -4; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onClicked: NotificationService.removeHistoryById(it.modelData.id) }
                                }
                            }
                        }
                        Text {
                            visible: !grp.open && grp.modelData.items.length > 1
                            leftPadding: 12
                            text: "+" + (grp.modelData.items.length - 1) + " · clique no nome pra abrir"
                            color: h.theme.textMuted; font.pixelSize: 9; font.family: h.font
                        }
                    }
                }
            }
        }
    }
}
