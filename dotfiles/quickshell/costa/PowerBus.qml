pragma Singleton

import Quickshell
import QtQuick

Singleton {
    id: root

    signal toggleRequested()

    function requestToggle() {
        root.toggleRequested();
    }
}
