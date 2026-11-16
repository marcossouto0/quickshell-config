// [cabeçalho] NotificationData.qml — Uma notificação ativa (o que o cartão mostra) + o tempo pra sumir.
// O tempo corre em passos de 100 ms e PAUSA com o mouse em cima (`hovered`); `progress` (1 → 0)
// é a barrinha embaixo do cartão. Crítica não some sozinha. Tempo padrão (quando o app manda
// 0/-1): BarSettings.notifTimeout. Usado em: NotificationService.qml e NotificationPopup.qml.

import QtQuick
import Quickshell.Services.Notifications
import "../bar"

QtObject {
    id: nd

    property Notification notification: null
    property bool closed: false

    property string seqId: ""
    property string notifId: ""
    property date received: new Date()

    property string summary: ""
    property string body: ""
    property string appIcon: ""
    property string appName: ""
    property string image: ""
    property var    actions: []          // sem a ação "default" (essa é o clique no cartão)
    property bool   hasDefault: false
    property int    urgency: NotificationUrgency.Normal
    readonly property bool critical: urgency === NotificationUrgency.Critical

    property bool hovered: false
    property bool expanded: false

    property real total: 5000
    property real remaining: total
    readonly property real progress: total > 0 ? Math.max(0, remaining / total) : 0

    function _readActions() {
        const all = notification ? notification.actions : [];
        hasDefault = all.some(a => a.identifier === "default");
        actions = all.filter(a => a.identifier !== "default").map(a => ({ identifier: a.identifier, text: a.text }));
    }

    readonly property Connections _conn: Connections {
        target: nd.notification
        function onClosed(): void {
            if (nd.closed) return;
            nd.closed = true;
            NotificationService._remove(nd);
            nd.destroy();
        }
        function onSummaryChanged(): void { if (nd.notification) nd.summary = nd.notification.summary || ""; }
        function onBodyChanged(): void { if (nd.notification) nd.body = nd.notification.body || ""; }
        function onAppIconChanged(): void { if (nd.notification) nd.appIcon = nd.notification.appIcon || ""; }
        function onAppNameChanged(): void { if (nd.notification) nd.appName = nd.notification.appName || ""; }
        function onImageChanged(): void { if (nd.notification) nd.image = nd.notification.image || ""; }
        function onUrgencyChanged(): void { if (nd.notification) nd.urgency = nd.notification.urgency; }
        function onActionsChanged(): void { nd._readActions(); }
    }

    readonly property Timer _timer: Timer {
        interval: 100
        repeat: true
        running: !nd.closed && !nd.hovered && !nd.critical
        onTriggered: {
            nd.remaining -= interval;
            if (nd.remaining <= 0) nd.dismiss();
        }
    }

    Component.onCompleted: {
        if (!notification) return;
        notifId   = String(notification.id || "");
        summary   = notification.summary   || "";
        body      = notification.body      || "";
        appIcon   = notification.appIcon   || "";
        appName   = notification.appName   || "";
        image     = notification.image     || "";
        urgency   = notification.urgency;
        // Quickshell entrega o expire_timeout do D-Bus em ms
        const raw = notification.expireTimeout;
        total = raw > 0 ? raw : BarSettings.notifTimeout * 1000;
        remaining = total;
        _readActions();
    }

    // some da tela (e avisa o app que foi fechada); continua no histórico
    function dismiss(): void {
        if (closed) return;
        closed = true;
        NotificationService._remove(nd);
        if (notification) try { notification.dismiss(); } catch(e) {}
        destroy();
    }

    function invokeAction(identifier): void {
        if (!identifier || closed) return;
        closed = true;
        NotificationService._remove(nd);
        if (notification) {
            const action = notification.actions.find(a => a.identifier === identifier);
            if (action) try { action.invoke(); } catch(e) {}
            else try { notification.dismiss(); } catch(e) {}
        }
        destroy();
    }
    // clique no cartão: ação padrão do app, se tiver; senão só fecha
    function activate(): void { if (hasDefault) invokeAction("default"); else dismiss(); }
}
