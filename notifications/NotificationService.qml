pragma Singleton

// [cabeçalho] NotificationService.qml — Servidor de notificações (D-Bus org.freedesktop.Notifications).
// Guarda: `notifications` (popups ativos, mais nova primeiro), `history` (até 100, perdido ao
// recarregar), Não perturbe, contagem de não lidas e o relógio `now` pro "há 2 min".
// O que aparece na tela (posição, tempo, quantas, monitores, som) vem de BarSettings
// (menu ⚙ → aba Notificações). Usado em: NotificationPopup.qml, NotificationHistory.qml,
// bar/Bar.qml (sino) e controlcenter/ControlCenter.qml.

import QtQuick
import Quickshell
import Quickshell.Services.Notifications
import "../bar"

Singleton {
    id: root

    property list<var> notifications: []
    property bool doNotDisturb: false
    readonly property int count: notifications.length
    property int _seqCounter: 0

    // histórico: objetos simples, mais novo primeiro (fica mesmo no "Não perturbe")
    property var history: []
    property int unread: 0
    readonly property int historyMax: 100

    // relógio compartilhado pros tempos relativos ("agora", "há 3 min")
    property date now: new Date()
    Timer { interval: 30000; running: true; repeat: true; onTriggered: root.now = new Date() }
    function relTime(d) {
        if (!d) return "";
        const s = Math.max(0, Math.floor((root.now.getTime() - d.getTime()) / 1000));
        if (s < 60) return "agora";
        if (s < 3600) return "há " + Math.floor(s / 60) + " min";
        if (s < 86400 && root.now.getDate() === d.getDate()) return Qt.formatDateTime(d, "HH:mm");
        return Qt.formatDateTime(d, "dd/MM HH:mm");
    }

    function stripMarkup(t) {
        return (t || "").replace(/<[^>]*>/g, "").replace(/&amp;/g, "&").replace(/&lt;/g, "<").replace(/&gt;/g, ">").replace(/&quot;/g, '"').replace(/&#39;/g, "'");
    }
    // ícone: caminho/URL direto, ou nome de ícone do tema
    // ícone: caminho/URL direto ou nome do tema; sem ícone, tenta o do .desktop pelo nome do app
    function iconSource(name, app) {
        let r = "";
        if (name && name.startsWith("/")) r = "file://" + name;
        else if (name && name.indexOf("://") >= 0) r = name;
        else if (name) r = Quickshell.iconPath(name, true);
        if (!r && app) {
            const e = DesktopEntries.heuristicLookup(app);
            if (e && e.icon) r = Quickshell.iconPath(e.icon, true);
        }
        return r || "";
    }
    function _record(n) {
        const item = {
            id: root._seqCounter,
            app: n.appName || "Sistema",
            icon: n.appIcon || "",
            image: n.image || "",
            summary: stripMarkup(n.summary),
            body: stripMarkup(n.body),
            time: new Date(),
            urgency: n.urgency
        };
        root.history = [item, ...root.history].slice(0, root.historyMax);
        root.unread += 1;
    }
    // histórico agrupado por app, na ordem da notificação mais recente de cada um
    readonly property var groups: {
        const order = [], map = {};
        for (const h of root.history) {
            if (!map[h.app]) { map[h.app] = { app: h.app, icon: h.icon, items: [] }; order.push(map[h.app]); }
            map[h.app].items.push(h);
        }
        return order;
    }
    function clearHistory(): void { root.history = []; root.unread = 0; }
    function removeHistoryById(id): void {
        root.history = root.history.filter(h => h.id !== id);
        if (root.unread > root.history.length) root.unread = root.history.length;
    }
    function clearApp(app): void {
        root.history = root.history.filter(h => h.app !== app);
        if (root.unread > root.history.length) root.unread = root.history.length;
    }
    // compatibilidade com código antigo
    function removeHistory(index): void { const h = root.history[index]; if (h) removeHistoryById(h.id); }
    function markRead(): void { root.unread = 0; }

    Component {
        id: notifDataComp
        NotificationData {}
    }

    NotificationServer {
        id: server
        actionsSupported:    true
        bodySupported:       true
        bodyMarkupSupported: true
        bodyHyperlinksSupported: true
        imageSupported:      true
        persistenceSupported: true
        keepOnReload:        false

        onNotification: function(notification) {
            if (!notification.appName && !notification.summary
                && !notification.body && !notification.image) return;

            root._record(notification);
            // "Não perturbe": fica no histórico, mas não aparece (crítica aparece mesmo assim)
            if (root.doNotDisturb && notification.urgency !== NotificationUrgency.Critical) return;

            notification.tracked = true;

            // mesma id (replaces_id): substitui o cartão antigo
            const idStr = String(notification.id || "");
            if (idStr !== "") {
                const existing = root.notifications.find(n => n.notifId === idStr);
                if (existing && !existing.closed) {
                    existing.closed = true;
                    root.notifications = root.notifications.filter(n => n !== existing);
                    existing.destroy();
                }
            }

            const data = notifDataComp.createObject(root, {
                notification: notification,
                seqId: String(root._seqCounter++)
            });
            root.notifications = [data, ...root.notifications];

            // limite de segurança (o popup mostra só BarSettings.notifMaxVisible e um "+N")
            while (root.notifications.length > 30) root.notifications[root.notifications.length - 1].dismiss();

            if (BarSettings.notifSound) {
                const critical = notification.urgency === NotificationUrgency.Critical;
                Quickshell.execDetached(["pw-play", critical ? Config.notifSoundCritical : Config.notifSound]);
            }
        }
    }

    function _remove(notifData): void {
        root.notifications = root.notifications.filter(n => n !== notifData);
    }
    function dismiss(notifData): void { if (notifData) notifData.dismiss(); }
    function dismissAll(): void {
        const toRemove = [...root.notifications];
        root.notifications = [];
        for (const n of toRemove) {
            if (!n.closed) {
                n.closed = true;
                if (n.notification) try { n.notification.dismiss(); } catch(e) {}
                n.destroy();
            }
        }
    }
}
