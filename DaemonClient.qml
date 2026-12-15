// SPDX-License-Identifier: GPL-3.0-or-later
//
// One JSON-lines client for the daemon socket. Every page talks through here.

pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    readonly property string socketPath: `${Quickshell.env("XDG_RUNTIME_DIR") || "/run/user/" + Quickshell.env("UID")}/caelestia-ardor-delta/daemon.sock`

    property bool connected: false
    property string lastError: ""
    property var _callbacks: ({})
    property var _queue: []
    property int _nextId: 1
    property bool _tried: false

    signal reconnected()

    function request(method, params, callback) {
        const id = root._nextId++;
        const line = JSON.stringify({ id: id, method: method, params: params || {} });
        if (callback)
            root._callbacks[id] = callback;
        if (root.connected) {
            socket.write(line + "\n");
            socket.flush();
        } else {
            root._queue.push(line);
        }
        return id;
    }

    function _flush() {
        for (const line of root._queue) {
            socket.write(line + "\n");
            socket.flush();
        }
        root._queue = [];
    }

    function _handle(line) {
        let message;
        try {
            message = JSON.parse(line);
        } catch (e) {
            console.warn("daemon: bad line", line);
            return;
        }
        const id = message.id;
        if (id === undefined)
            return;
        const callback = root._callbacks[id];
        delete root._callbacks[id];
        if (message.error) {
            root.lastError = message.error.message || message.error.code || "error";
            if (callback)
                callback(null, root.lastError, message.error.code || "");
        } else if (callback) {
            callback(message.result, "", "");
        }
    }

    Socket {
        id: socket

        path: root.socketPath

        parser: SplitParser {
            splitMarker: "\n"
            onRead: data => root._handle(data)
        }

        onConnectionStateChanged: {
            root.connected = socket.connected;
            if (socket.connected) {
                root.lastError = "";
                root._flush();
                root.reconnected();
            } else {
                root._queue = [];
                root.reconnected();
            }
        }

        onError: error => {
            root.lastError = String(error);
        }
    }

    Timer {
        interval: 1500
        running: !root.connected
        repeat: true
        onTriggered: socket.connected = true
    }

    Component.onCompleted: socket.connected = true
}
