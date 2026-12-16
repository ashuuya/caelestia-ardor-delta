// SPDX-License-Identifier: GPL-3.0-or-later
//
// Live RU/EN UI language. English strings are applied by the same longest-match
// fragment table the original app used, so every label translates as a whole.

pragma Singleton

import QtQuick
import Quickshell
import "i18n-map.js" as Map

Singleton {
    id: root

    property string language: "ru"
    property string appVersion: ""
    readonly property bool english: root.language === "en"
    readonly property bool _sorted: { Map.pairs.sort((a, b) => b[0].length - a[0].length); return true; }

    function t(text) {
        if (!root.english || !text)
            return text;
        let out = String(text);
        for (const pair of Map.pairs) {
            if (out.indexOf(pair[0]) !== -1)
                out = out.split(pair[0]).join(pair[1]);
        }
        return out;
    }

    function setLanguage(code) {
        root.language = code === "en" ? "en" : "ru";
        DaemonClient.request("setting", { key: "language", value: root.language }, (result, err) => {
            if (!result && err)
                console.warn("language: save failed", err);
        });
    }

    function load() {
        DaemonClient.request("settings", {}, (result, err) => {
            if (result && result.version !== undefined)
                root.appVersion = String(result.version);
            if (result && (result.language === "ru" || result.language === "en"))
                root.language = result.language;
        });
    }
}
