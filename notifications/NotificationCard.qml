// [cabeçalho] NotificationCard.qml — Um cartão de notificação (veja NotificationPopup.qml).
// `n` = NotificationData. Entra deslizando do lado da tela (`slideFrom`: 1 direita, -1 esquerda).
// Usado em: NotificationPopup.qml.

import Quickshell
import Quickshell.Widgets
import Quickshell.Services.Notifications
import QtQuick
import "../bar"

Rectangle {
    id: card
    property var n
    property var theme
    property string font: Config.font
    property int slideFrom: 1
    readonly property color accent: n && n.critical ? theme.accentRed
                                  : n && n.urgency === NotificationUrgency.Low ? theme.textMuted : theme.accentPrimary

    height: content.implicitHeight + 22
    radius: 14
    color: Qt.rgba(theme.bgBase.r, theme.bgBase.g, theme.bgBase.b, 0.97)
    border.width: 1
    border.color: n && n.critical ? theme.accentRed : hover.hovered ? Qt.rgba(accent.r, accent.g, accent.b, 0.6) : theme.bgBorder
    clip: true

    Accessible.role: Accessible.StaticText
    Accessible.name: (n && n.critical ? "[Crítica] " : "") + (n ? (n.appName || "Notificação") + ": " + n.summary : "")

    // entrada: desliza + aparece
    property real slide: 1
    opacity: 1 - slide
    transform: Translate { x: card.slide * 60 * card.slideFrom }
    Component.onCompleted: slideIn.start()
    NumberAnimation { id: slideIn; target: card; property: "slide"; from: 1; to: 0; duration: 260; easing.type: Easing.OutCubic }

    HoverHandler {
        id: hover
        onHoveredChanged: if (card.n) card.n.hovered = hovered
    }
    // clique no cartão = ação padrão (ou fecha); direito = fecha
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: (m) => { if (!card.n) return; if (m.button === Qt.RightButton) card.n.dismiss(); else card.n.activate(); }
    }

    // faixa lateral com a cor da urgência
    Rectangle {
        width: 3
        height: parent.height - 20
        radius: 2
        anchors.left: parent.left
        anchors.leftMargin: 6
        anchors.verticalCenter: parent.verticalCenter
        color: card.accent
    }

    Column {
        id: content
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.leftMargin: 16
        anchors.rightMargin: 12
        anchors.topMargin: 10
        spacing: 6

        // cabeçalho: ícone · app · tempo ............ X
        Item {
            width: parent.width
            height: 20
            IconImage {
                id: appIcon
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                implicitSize: 16
                visible: source !== ""
                source: card.n ? NotificationService.iconSource(card.n.appIcon, card.n.appName) : ""
            }
            Text {
                id: appText
                anchors.left: appIcon.visible ? appIcon.right : parent.left
                anchors.leftMargin: appIcon.visible ? 6 : 0
                anchors.verticalCenter: parent.verticalCenter
                width: Math.min(implicitWidth, parent.width - 140)
                elide: Text.ElideRight
                text: card.n ? (card.n.appName || "Notificação") : ""
                color: card.accent
                font.pixelSize: 11
                font.bold: true
                font.family: card.font
            }
            Text {
                anchors.left: appText.right
                anchors.leftMargin: 6
                anchors.verticalCenter: parent.verticalCenter
                text: card.n ? "· " + NotificationService.relTime(card.n.received) + (card.n.critical ? "  · crítica" : "") : ""
                color: card.n && card.n.critical ? card.theme.accentRed : card.theme.textMuted
                font.pixelSize: 10
                font.family: card.font
            }
            Rectangle {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                width: 22; height: 22; radius: 11
                color: xArea.containsMouse ? Qt.rgba(card.theme.accentRed.r, card.theme.accentRed.g, card.theme.accentRed.b, 0.2) : "transparent"
                Text { anchors.centerIn: parent; text: "󰅖"; color: xArea.containsMouse ? card.theme.accentRed : card.theme.textMuted; font.pixelSize: 13; font.family: Config.iconFont }
                MouseArea { id: xArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: if (card.n) card.n.dismiss() }
            }
        }

        // texto + imagem
        Item {
            width: parent.width
            height: Math.max(textCol.implicitHeight, img.visible ? img.height : 0)
            Column {
                id: textCol
                anchors.left: parent.left
                anchors.right: img.visible ? img.left : parent.right
                anchors.rightMargin: img.visible ? 10 : 0
                spacing: 3
                Text {
                    width: parent.width
                    visible: text !== ""
                    text: card.n ? card.n.summary : ""
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    maximumLineCount: card.n && card.n.expanded ? 6 : 2
                    elide: Text.ElideRight
                    color: card.theme.textPrimary
                    font.pixelSize: 13
                    font.bold: true
                    font.family: card.font
                }
                Text {
                    id: bodyText
                    width: parent.width
                    visible: text !== ""
                    text: card.n ? card.n.body.replace(/\n/g, "<br>") : ""
                    textFormat: Text.StyledText
                    wrapMode: Text.Wrap
                    maximumLineCount: card.n && card.n.expanded ? 40 : 3
                    elide: Text.ElideRight
                    color: card.theme.textSecondary
                    linkColor: card.theme.accentPrimary
                    font.pixelSize: 11
                    font.family: card.font
                    onLinkActivated: (link) => Qt.openUrlExternally(link)
                }
                Text {
                    visible: bodyText.truncated || (card.n && card.n.expanded)
                    text: card.n && card.n.expanded ? "mostrar menos" : "mostrar mais"
                    color: card.theme.accentPrimary
                    font.pixelSize: 10
                    font.family: card.font
                    MouseArea { anchors.fill: parent; anchors.margins: -3; cursorShape: Qt.PointingHandCursor; onClicked: if (card.n) card.n.expanded = !card.n.expanded }
                }
            }
            ClippingRectangle {
                id: img
                anchors.right: parent.right
                anchors.top: parent.top
                visible: card.n && card.n.image !== "" && imgItem.status !== Image.Error
                width: 60; height: 60; radius: 10
                color: card.theme.bgSurface
                Image {
                    id: imgItem
                    anchors.fill: parent
                    fillMode: Image.PreserveAspectCrop
                    source: card.n ? NotificationService.iconSource(card.n.image) : ""
                    sourceSize.width: 120; sourceSize.height: 120
                    asynchronous: true
                }
            }
        }

        // ações
        Flow {
            width: parent.width
            spacing: 6
            visible: card.n && card.n.actions.length > 0
            Repeater {
                model: card.n ? card.n.actions : []
                Rectangle {
                    required property var modelData
                    width: Math.max(70, aText.implicitWidth + 22)
                    height: 26
                    radius: 8
                    color: aArea.containsMouse ? Qt.rgba(card.accent.r, card.accent.g, card.accent.b, 0.3) : card.theme.bgSurface
                    border.width: 1
                    border.color: aArea.containsMouse ? card.accent : card.theme.bgBorder
                    Text { id: aText; anchors.centerIn: parent; text: parent.modelData.text; color: card.theme.textPrimary; font.pixelSize: 11; font.family: card.font }
                    MouseArea { id: aArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: if (card.n) card.n.invokeAction(parent.modelData.identifier) }
                }
            }
        }
    }

    // tempo restante (pausa com o mouse em cima; crítica não tem)
    Rectangle {
        visible: card.n && !card.n.critical
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        anchors.leftMargin: 14
        anchors.bottomMargin: 4
        height: 2
        radius: 1
        width: (parent.width - 28) * (card.n ? card.n.progress : 0)
        color: Qt.rgba(card.accent.r, card.accent.g, card.accent.b, hover.hovered ? 0.35 : 0.8)
        Behavior on width { NumberAnimation { duration: 100 } }
    }
}
