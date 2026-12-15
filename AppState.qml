// SPDX-License-Identifier: GPL-3.0-or-later
//
// Device state and editable draft shared by all pages.

pragma Singleton

import QtQuick
import Quickshell

Singleton {
    id: root

    property bool connected: false
    property bool loading: false
    property bool busy: false
    property string error: ""
    property string notice: ""
    property var status: ({})
    property var draft: ({})
    readonly property bool live: root.connected && root.status && root.status.hidrawPath !== undefined
    readonly property bool modified: {
        if (!root.live || !root.draft)
            return false;
        return JSON.stringify(root.draft) !== JSON.stringify(root.status);
    }

    function clone(o) {
        return JSON.parse(JSON.stringify(o || ({})));
    }

    function refresh() {
        if (root.busy)
            return;
        root.loading = true;
        root.notice = "";
        DaemonClient.request("status", {}, (result, err) => {
            root.loading = false;
            if (!result) {
                root.connected = false;
                root.status = ({});
                root.draft = ({});
                root.error = err || "Нет связи с демоном";
                return;
            }
            root.connected = true;
            root.error = "";
            root.status = root.clone(result);
            root.draft = root.clone(result);
        });
    }

    function update(key, value) {
        if (!root.live)
            return;
        const next = root.clone(root.draft);
        next[key] = value;
        root.draft = next;
    }

    function updateArray(key, index, value) {
        if (!root.live)
            return;
        const next = root.clone(root.draft);
        const arr = next[key] || [];
        arr[index] = value;
        next[key] = arr;
        root.draft = next;
    }

    function reset() {
        if (!root.live)
            return;
        root.draft = root.clone(root.status);
        root.notice = "Несохранённые изменения отменены";
        root.error = "";
    }

    function apply() {
        if (!root.live || root.busy)
            return;
        root.busy = true;
        root.notice = "";
        root.error = "";
        DaemonClient.request("apply", root.draft, (result, err) => {
            root.busy = false;
            if (!result) {
                root.error = err || "Не удалось применить";
                return;
            }
            root.status = root.clone(result);
            root.draft = root.clone(result);
            root.notice = result.writes > 0 ? `Сохранено во флеш-память (полей: ${result.writes})` : "Изменений нет";
        });
    }

    function backup() {
        if (!root.live || root.busy)
            return;
        root.busy = true;
        root.notice = "";
        root.error = "";
        DaemonClient.request("backup", {}, (result, err) => {
            root.busy = false;
            if (!result) {
                root.error = "Ошибка сохранения бэкапа: " + (err || "");
                return;
            }
            root.notice = "Бэкап сохранён: " + result.path;
        });
    }

    function restore() {
        if (!root.live || root.busy)
            return;
        root.busy = true;
        root.notice = "";
        root.error = "";
        DaemonClient.request("restore", {}, (result, err) => {
            root.busy = false;
            if (!result) {
                root.error = "Ошибка восстановления: " + (err || "");
                return;
            }
            root.status = root.clone(result);
            root.draft = root.clone(result);
            root.notice = `Заводские настройки восстановлены (обновлено полей: ${result.writes})`;
        });
    }

    Connections {
        target: DaemonClient

        function onReconnected() {
            if (DaemonClient.connected)
                root.refresh();
            else {
                root.connected = false;
                root.status = ({});
                root.draft = ({});
            }
        }
    }
}
