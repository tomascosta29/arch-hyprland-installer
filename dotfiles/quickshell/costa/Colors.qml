pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: root

    // Placeholders until colors.css is loaded from the active theme symlink.
    property color background: "#101010"
    property color backgroundAlt1: "#181818"
    property color backgroundAlt2: "#202020"
    property color backgroundAlt3: "#282828"
    property color backgroundAlt4: "#303030"
    property color foreground: "#e8e8e8"
    property color foregroundDim: "#888888"
    property color softBlue: "#5a8fd6"
    property color softCyan: "#5acfcf"
    property color softGreen: "#6b9e7a"
    property color softYellow: "#c9b464"
    property color softPeach: "#d4a261"
    property color softLavender: "#9d79d6"
    property color softRed: "#c94f6d"
    property color softGrey: "#61758a"

    // Compatibility aliases used by the bar modules.
    readonly property color backgroundAlt: backgroundAlt1
    readonly property color accent: softBlue
    readonly property color cyan: softCyan
    readonly property color lavender: softLavender
    readonly property color red: softRed
    readonly property color yellow: softYellow

    readonly property int barHeight: 46
    readonly property int barMargin: 8
    readonly property int barSideMargin: 10
    readonly property int pillRadius: 18
    readonly property int innerPillHeight: 32
    readonly property int iconSize: 19
    readonly property int dotSize: 8

    readonly property string palettePath: Quickshell.env("HOME") + "/.config/quickshell/costa/colors.css"

    function applyCss(payload) {
        const map = {};
        const pattern = /@define-color\s+([\w-]+)\s+(#[A-Fa-f0-9]{6})\s*;/gi;
        let match = pattern.exec(payload);
        while (match !== null) {
            map[match[1].toLowerCase()] = match[2];
            match = pattern.exec(payload);
        }

        function take(name, fallback) {
            return map[name] || fallback;
        }

        root.background = take("background", root.background);
        root.backgroundAlt1 = take("background-alt1", root.backgroundAlt1);
        root.backgroundAlt2 = take("background-alt2", root.backgroundAlt2);
        root.backgroundAlt3 = take("background-alt3", root.backgroundAlt3);
        root.backgroundAlt4 = take("background-alt4", root.backgroundAlt4);
        root.foreground = take("foreground", root.foreground);
        root.foregroundDim = take("foreground-dim", root.foregroundDim);
        root.softBlue = take("soft-blue", root.softBlue);
        root.softCyan = take("soft-cyan", root.softCyan);
        root.softGreen = take("soft-green", root.softGreen);
        root.softYellow = take("soft-yellow", root.softYellow);
        root.softPeach = take("soft-peach", root.softPeach);
        root.softLavender = take("soft-lavender", root.softLavender);
        root.softRed = take("soft-red", root.softRed);
        root.softGrey = take("soft-grey", root.softGrey);
    }

    FileView {
        path: root.palettePath
        watchChanges: true
        onFileChanged: reload()
        onLoaded: root.applyCss(text())
    }
}
