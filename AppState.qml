// SPDX-License-Identifier: GPL-3.0-or-later
//
// Device state, editable draft, section bookkeeping and toasts shared by all
// pages. Every write goes through the daemon.

pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property bool connected: false
    property bool loading: false
    property bool busy: false
    property bool asleep: false
    property bool notFound: false
    property bool windowVisible: true
    property string error: ""
    property string errorCode: ""
    property var status: ({})
    property var draft: ({})
    property string toastText: ""
    property bool toastError: false
    property int _toastToken: 0

    readonly property bool live: root.connected && !root.notFound && root.status && root.status.hidrawPath !== undefined
    readonly property bool modified: {
        if (!root.live || !root.draft)
            return false;
        return JSON.stringify(root.draft) !== JSON.stringify(root.status);
    }

    readonly property var sectionFields: ({
        sensor: ["reportRate", "lodCode"],
        dpi: ["maxDpiStages", "currentDpiStage", "dpiStages", "dpiColors"],
        tracking: ["motionSync", "angleSnap", "ripple"],
        response: ["debounceMs", "sensorMode", "perfState", "perfTimeCode", "turbo20k"],
        power: ["sleepCode"],
        led: ["lightMode", "lightBrightness", "lightSpeed"],
        buttons: ["buttons"]
    })

    function clone(o) {
        // JSON round-trip only makes sense for objects/arrays: false, 0 and ""
        // are valid setting values and must stay primitives.
        if (o === null || typeof o !== "object")
            return o;
        return JSON.parse(JSON.stringify(o));
    }

    function toast(text, isError) {
        root._toastToken += 1;
        root.toastText = text;
        root.toastError = !!isError;
        toastTimer.restart();
    }

    function _errorText(code, fallback) {
        if (code === "asleep")
            return I18n.t("Мышь находится в режиме сна. Сдвиньте её для чтения памяти.");
        if (code === "not_found")
            return I18n.t("Мышь не найдена. Подключите её по USB или 2.4 ГГц.");
        return I18n.t(fallback || "Ошибка связи с мышью");
    }

    function refresh(silent) {
        if (root.busy || (root.loading && !silent))
            return;
        if (!silent)
            root.loading = true;
        DaemonClient.request("status", {}, (result, err, code) => {
            root.loading = false;
            if (!result) {
                root.errorCode = code || "protocol";
                root.error = root._errorText(code, err);
                if (code === "asleep") {
                    root.asleep = true;
                    if (!root.live) {
                        root.status = ({});
                        root.draft = ({});
                    }
                    return;
                }
                root.asleep = false;
                if (code === "not_found" || code === "no_access" || code === "protocol" || code === "io") {
                    root.notFound = true;
                    root.connected = false;
                    root.status = ({});
                    root.draft = ({});
                }
                if (!silent)
                    root.toast(root.error, true);
                return;
            }
            const woke = root.asleep;
            root.connected = true;
            root.notFound = false;
            root.asleep = false;
            root.error = "";
            root.errorCode = "";
            // A silent wake poll must not wipe edits the user is making.
            if (silent && root.live && root.modified)
                root.status = root.clone(result);
            else {
                root.status = root.clone(result);
                root.draft = root.clone(result);
            }
            if (!silent && !root.busy)
                root.toast(I18n.t("Настройки прочитаны из памяти мыши"));
            else if (woke)
                root.toast(I18n.t("Мышь проснулась"));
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

    function dirtyCount(section) {
        if (!root.live)
            return 0;
        const a = root.status;
        const b = root.draft;
        const changed = k => JSON.stringify(a[k]) !== JSON.stringify(b[k]);
        switch (section) {
        case "sensor":
            return (changed("reportRate") ? 1 : 0) + (changed("lodCode") ? 1 : 0);
        case "dpi": {
            let n = 0;
            const stages = b.maxDpiStages || 0;
            for (let i = 0; i < stages; ++i) {
                if ((a.dpiStages || [])[i] !== (b.dpiStages || [])[i])
                    n++;
                if ((a.dpiColors || [])[i] !== (b.dpiColors || [])[i])
                    n++;
            }
            if (a.maxDpiStages !== b.maxDpiStages)
                n++;
            if (a.currentDpiStage !== b.currentDpiStage)
                n++;
            return n;
        }
        case "tracking":
            return (changed("motionSync") ? 1 : 0) + (changed("angleSnap") ? 1 : 0) + (changed("ripple") ? 1 : 0);
        case "response":
            return (changed("debounceMs") ? 1 : 0) + (changed("sensorMode") ? 1 : 0) + (changed("perfState") ? 1 : 0) + (changed("perfTimeCode") ? 1 : 0) + (changed("turbo20k") ? 1 : 0);
        case "power":
            return changed("sleepCode") ? 1 : 0;
        case "led":
            return (changed("lightBrightness") ? 1 : 0) + (changed("lightSpeed") ? 1 : 0) + (changed("lightMode") ? 1 : 0) + (changed("lightMode") && b.lightMode !== 0 && a.lightMode === 0 ? 1 : 0);
        case "buttons": {
            let n = 0;
            for (let i = 0; i < 6; ++i) {
                if ((a.buttons || [])[i] !== (b.buttons || [])[i])
                    n++;
            }
            return n;
        }
        }
        return 0;
    }

    function resetSection(section) {
        if (!root.live)
            return;
        const next = root.clone(root.draft);
        for (const key of root.sectionFields[section] || [])
            next[key] = root.clone(root.status[key]);
        root.draft = next;
        root.toast(I18n.t("Несохранённые изменения отменены"));
    }

    function reset() {
        if (!root.live)
            return;
        root.draft = root.clone(root.status);
        root.error = "";
        root.toast(I18n.t("Несохранённые изменения отменены"));
    }

    function _finishApply(section, result, err, code) {
        root.busy = false;
        if (!result) {
            root.errorCode = code || "";
            if (code === "asleep") {
                root.asleep = true;
                root.error = I18n.t("Мышь в режиме сна — слегка сдвиньте её для чтения настроек (автоопрос каждые 2 с)");
                root.toast(I18n.t("Мышь уснула перед записью — сдвиньте её и нажмите «Применить» снова"), true);
            } else {
                root.toast(I18n.t("Не удалось применить: ") + (err || ""), true);
            }
            return;
        }
        root.error = "";
        root.asleep = false;
        root.status = root.clone(result);
        if (section) {
            const next = root.clone(root.draft);
            for (const key of root.sectionFields[section] || [])
                next[key] = root.clone(result[key]);
            root.draft = next;
        } else {
            root.draft = root.clone(result);
        }
        const writes = result.writes || 0;
        if (writes > 0) {
            const s = result;
            root.toast(I18n.t("Сохранено во флеш-память (изменений: ") + writes + I18n.t("): ") + `${s.dpiStages[s.currentDpiStage]} DPI · ${s.reportRate} ` + I18n.t("Гц"));
        } else {
            root.toast(I18n.t("Изменений нет"));
        }
    }

    function apply() {
        if (!root.live || root.busy)
            return;
        root.busy = true;
        root.error = "";
        DaemonClient.request("apply", root.draft, (result, err, code) => root._finishApply("", result, err, code));
    }

    function applySection(section) {
        if (!root.live || root.busy || root.dirtyCount(section) === 0)
            return;
        root.busy = true;
        root.error = "";
        const target = root.clone(root.status);
        for (const key of root.sectionFields[section] || [])
            target[key] = root.clone(root.draft[key]);
        DaemonClient.request("apply", target, (result, err, code) => root._finishApply(section, result, err, code));
    }

    function backup() {
        if (!root.live || root.busy)
            return;
        root.busy = true;
        root.error = "";
        DaemonClient.request("backup", {}, (result, err, code) => {
            root.busy = false;
            if (!result) {
                root.toast(I18n.t("Ошибка сохранения бэкапа: ") + (err || ""), true);
                return;
            }
            const name = String(result.path).split("/").pop();
            root.toast(I18n.t("Бэкап сохранён: ") + name);
        });
    }

    function restore(path) {
        if (!root.live || root.busy)
            return;
        root.busy = true;
        root.error = "";
        const params = path ? { path: path } : {};
        DaemonClient.request("restore", params, (result, err, code) => {
            root.busy = false;
            if (!result) {
                root.toast(I18n.t("Ошибка восстановления: ") + (err || ""), true);
                return;
            }
            root.status = root.clone(result);
            root.draft = root.clone(result);
            root.toast(I18n.t("Заводские настройки восстановлены (обновлено полей: ") + (result.writes || 0) + ")");
        });
    }


    // The tray refreshes the device on a right-click; mirror its fresh
    // snapshot into the window when it actually changed the device state.
    FileView {
        id: traySnapshot

        path: (Quickshell.env("XDG_RUNTIME_DIR") || "/run/user/" + Quickshell.env("UID")) + "/ardor-delta-tray/snapshot.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            if (!root.windowVisible)
                return;
            let snap;
            try {
                snap = JSON.parse(text());
            } catch (e) {
                return;
            }
            if (!snap || !snap.hidrawPath || !root.status || !root.status.hidrawPath)
                return;
            if (JSON.stringify(snap.dpiStages) === JSON.stringify(root.status.dpiStages)
                    && JSON.stringify(snap.buttons) === JSON.stringify(root.status.buttons)
                    && snap.hidrawPath === root.status.hidrawPath
                    && snap.usbPid === root.status.usbPid
                    && snap.deviceType === root.status.deviceType
                    && snap.firmware === root.status.firmware
                    && snap.batteryPercent === root.status.batteryPercent
                    && snap.batteryCharging === root.status.batteryCharging
                    && snap.batteryMv === root.status.batteryMv
                    && snap.reportRate === root.status.reportRate
                    && snap.maxDpiStages === root.status.maxDpiStages
                    && snap.currentDpiStage === root.status.currentDpiStage
                    && snap.lodCode === root.status.lodCode
                    && snap.debounceMs === root.status.debounceMs
                    && snap.motionSync === root.status.motionSync
                    && snap.angleSnap === root.status.angleSnap
                    && snap.ripple === root.status.ripple
                    && snap.sleepCode === root.status.sleepCode
                    && snap.sensorMode === root.status.sensorMode
                    && snap.perfState === root.status.perfState
                    && snap.perfTimeCode === root.status.perfTimeCode
                    && snap.turbo20k === root.status.turbo20k
                    && snap.lightMode === root.status.lightMode
                    && snap.lightBrightness === root.status.lightBrightness
                    && snap.lightSpeed === root.status.lightSpeed)
                return;
            root.refresh(true);
        }
    }

    Timer {
        id: toastTimer
        interval: 3800
        onTriggered: root.toastText = ""
    }

    Timer {
        interval: 2000
        repeat: true
        running: root.asleep && !root.busy && root.windowVisible
        onTriggered: root.refresh(true)
    }

    Connections {
        target: DaemonClient

        function onReconnected() {
            if (DaemonClient.connected) {
                I18n.load();
                root.refresh(true);
            } else {
                root.connected = false;
                root.status = ({});
                root.draft = ({});
            }
        }
    }

    Component.onCompleted: {
        I18n.load();
        root.refresh();
    }
}
