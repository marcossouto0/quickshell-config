pragma Singleton

// [cabeçalho] NotificationService.qml — Servidor de notificações: lista ativa, histórico (máx. 50, perdido ao recarregar), Não perturbe.
// Usado em: NotificationPopup.qml e Bar.qml (sininho/histórico).

import QtQuick
import Quickshell
import Quickshell.Services.Notifications

Singleton {
    id: root

    property list<var> notifications: []
    property bool doNotDisturb: false
    readonly property int count: notifications.length
    property int _seqCounter: 0

    // History (kept even in "Não perturbe" mode); plain objects, newest first
    property var history: []
    property int unread: 0
    readonly property int historyMax: 50

    function _stripMarkup(t) {
        return (t || "").replace(/<[^>]*>/g, "").replace(/&amp;/g, "&").replace(/&lt;/g, "<").replace(/&gt;/g, ">").replace(/&quot;/g, '"').replace(/&#39;/g, "'");
    }
    function _record(n) {
        const item = {
            app: n.appName || "",
            icon: n.appIcon || "",
            summary: _stripMarkup(n.summary),
            body: _stripMarkup(n.body),
            time: new Date(),
            urgency: n.urgency
        };
        root.history = [item, ...root.history].slice(0, root.historyMax);
        root.unread += 1;
    }
    function clearHistory(): void { root.history = []; root.unread = 0; }
    function removeHistory(index): void {
        const h = root.history.slice();
        h.splice(index, 1);
        root.history = h;
        if (root.unread > h.length) root.unread = h.length;
    }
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
        imageSupported:      true
        keepOnReload:        false

        onNotification: function(notification) {
            if (!notification.appName && !notification.summary
                && !notification.body && !notification.image) return;

            root._record(notification);
            // "Não perturbe": keep it in the history, but don't show a popup
            if (root.doNotDisturb) return;

            notification.tracked = true;

            const idStr = String(notification.id || "");
            if (idStr !== "") {
                const existing = root.notifications.find(function(n) {
                    return n.notifId === idStr;
                });
                if (existing && !existing.closed) {
                    existing.closed = true;
                    root.notifications = root.notifications.filter(function(n) {
                        return n !== existing;
                    });
                    existing.destroy();
                }
            }

            const data = notifDataComp.createObject(root, {
                notification: notification,
                seqId: String(root._seqCounter++)
            });

            root.notifications = [data, ...root.notifications];

            if (root.notifications.length > 5) {
                root.notifications[root.notifications.length - 1].dismiss();
            }
        }
    }

    function _remove(notifData): void {
        root.notifications = root.notifications.filter(function(n) {
            return n !== notifData;
        });
    }

    function dismiss(notifData): void {
        if (notifData) notifData.dismiss();
    }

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
