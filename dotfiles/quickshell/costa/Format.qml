pragma Singleton

import Quickshell
import QtQuick

Singleton {
    id: root

    function rateText(bytesPerSecond) {
        if (bytesPerSecond < 1024)
            return Math.round(bytesPerSecond) + "B";
        if (bytesPerSecond < 1024 * 1024)
            return (bytesPerSecond / 1024).toFixed(bytesPerSecond < 10240 ? 1 : 0) + "K";
        return (bytesPerSecond / 1024 / 1024).toFixed(1) + "M";
    }

    function byteText(bytes) {
        if (bytes < 1024 * 1024 * 1024)
            return (bytes / 1024 / 1024).toFixed(0) + "M";
        return (bytes / 1024 / 1024 / 1024).toFixed(1) + "G";
    }

    function rateTextVerbose(bytesPerSecond) {
        if (bytesPerSecond < 1024)
            return Math.round(bytesPerSecond) + " B/s";
        if (bytesPerSecond < 1024 * 1024)
            return (bytesPerSecond / 1024).toFixed(bytesPerSecond < 10240 ? 1 : 0) + " KB/s";
        return (bytesPerSecond / 1024 / 1024).toFixed(1) + " MB/s";
    }

    function byteTextVerbose(bytes) {
        if (bytes < 1024 * 1024 * 1024)
            return (bytes / 1024 / 1024).toFixed(0) + " MB";
        return (bytes / 1024 / 1024 / 1024).toFixed(1) + " GB";
    }

    function kbToGiB(kb) {
        return (Number(kb) || 0) / 1024 / 1024;
    }

    function formatUptime(seconds) {
        if (!seconds || seconds < 60)
            return seconds > 0 ? seconds + "s" : "—";
        const days = Math.floor(seconds / 86400);
        const hours = Math.floor((seconds % 86400) / 3600);
        const minutes = Math.floor((seconds % 3600) / 60);
        const parts = [];
        if (days > 0)
            parts.push(days + "d");
        if (hours > 0)
            parts.push(hours + "h");
        if (minutes > 0 && days === 0)
            parts.push(minutes + "m");
        return parts.length > 0 ? parts.join(" ") : "—";
    }

    function usageColor(ratio, warm, hot) {
        if (ratio >= hot)
            return Colors.red;
        if (ratio >= warm)
            return Colors.yellow;
        return Colors.accent;
    }

    function shortCpuModel(model) {
        const text = model || "";
        if (text.length <= 48)
            return text;
        return text.replace(/\(R\)|\(TM\)|CPU|Processor/g, "").replace(/\s+/g, " ").trim().slice(0, 48) + "…";
    }
}
