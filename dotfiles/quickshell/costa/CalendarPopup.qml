import Quickshell
import Quickshell.Hyprland
import QtQuick

PopupWindow {
    id: root

    property Item anchorItem
    property date viewDate: new Date()
    property date selectedDate: new Date()
    property int clockTick: 0

    readonly property date today: clock.date
    readonly property int viewYear: root.viewDate.getFullYear()
    readonly property int viewMonth: root.viewDate.getMonth()
    readonly property var monthCells: {
        root.selectedDate;
        root.today;
        return root.buildMonthCells(root.viewYear, root.viewMonth);
    }
    readonly property var weekDays: {
        root.today;
        return root.buildWeekDays(root.today);
    }
    readonly property int dayOfYear: root.dayOfYearFor(root.today)
    readonly property int yearDays: root.isLeap(root.today.getFullYear()) ? 366 : 365
    readonly property real yearProgress: root.dayOfYear / root.yearDays
    readonly property string selectedIso: Qt.formatDate(root.selectedDate, "yyyy-MM-dd")
    readonly property string selectedRelative: root.relativeLabel(root.selectedDate)
    readonly property bool hasWeather: Telemetry.weather !== ""
    readonly property string localTime: {
        root.clockTick;
        root.today;
        return root.formatClock(root.today, undefined);
    }
    readonly property string utcTime: {
        root.clockTick;
        root.today;
        return root.formatClock(root.today, "UTC");
    }

    visible: false
    implicitWidth: 372
    implicitHeight: panel.implicitHeight
    color: "transparent"

    anchor.item: root.anchorItem
    anchor.edges: Edges.Bottom
    anchor.gravity: Edges.Bottom
    anchor.margins.top: 8
    anchor.adjustment: PopupAdjustment.FlipY | PopupAdjustment.SlideX | PopupAdjustment.SlideY

    function open() {
        if (!root.anchorItem)
            return;
        root.viewDate = new Date(root.today.getFullYear(), root.today.getMonth(), 1);
        root.selectedDate = new Date(root.today);
        root.clockTick++;
        root.anchor.updateAnchor();
        root.visible = true;
        focusGrab.active = true;
    }

    function close() {
        root.visible = false;
        focusGrab.active = false;
    }

    function toggle() {
        if (root.visible)
            root.close();
        else
            root.open();
    }

    function isLeap(year) {
        return (year % 4 === 0 && year % 100 !== 0) || year % 400 === 0;
    }

    function daysInMonth(year, month) {
        return new Date(year, month + 1, 0).getDate();
    }

    function sameDay(left, right) {
        return left.getFullYear() === right.getFullYear()
            && left.getMonth() === right.getMonth()
            && left.getDate() === right.getDate();
    }

    function dayOfYearFor(date) {
        // Compute in UTC to avoid DST skew: after spring-forward a local-time
        // span contains a 23-hour day, which would undercount the day-of-year.
        // Match daysBetween() below and use whole-UTC-day epoch math.
        const start = Date.UTC(date.getFullYear(), 0, 0);
        const end = Date.UTC(date.getFullYear(), date.getMonth(), date.getDate());
        return Math.round((end - start) / 86400000);
    }

    function daysBetween(from, to) {
        const start = Date.UTC(from.getFullYear(), from.getMonth(), from.getDate());
        const end = Date.UTC(to.getFullYear(), to.getMonth(), to.getDate());
        return Math.round((end - start) / 86400000);
    }

    function relativeLabel(date) {
        const delta = root.daysBetween(root.today, date);
        if (delta === 0)
            return "Today";
        if (delta === 1)
            return "Tomorrow";
        if (delta === -1)
            return "Yesterday";
        if (delta > 1)
            return "In " + delta + " days";
        return Math.abs(delta) + " days ago";
    }

    function shiftMonth(delta) {
        root.viewDate = new Date(root.viewYear, root.viewMonth + delta, 1);
    }

    function goToday() {
        root.viewDate = new Date(root.today.getFullYear(), root.today.getMonth(), 1);
        root.selectedDate = new Date(root.today);
    }

    function selectDay(date) {
        if (!date)
            return;
        root.selectedDate = new Date(date);
        root.viewDate = new Date(date.getFullYear(), date.getMonth(), 1);
    }

    function copySelected() {
        Quickshell.execDetached(["wl-copy", root.selectedIso]);
        StageBus.push("󰆏", "Date copied", root.selectedIso, -1, Colors.cyan, 1600, 20, "");
    }

    function formatClock(date, timeZone) {
        const hour12 = Profile.clockFormat === "12h";
        try {
            const options = {
                hour: "2-digit",
                minute: "2-digit",
                hour12: hour12,
            };
            if (timeZone)
                options.timeZone = timeZone;
            return date.toLocaleTimeString([], options);
        } catch (error) {
            if (timeZone === "UTC")
                return date.toISOString().slice(11, 16) + " UTC";
            return Qt.formatDateTime(date, hour12 ? "h:mm AP" : "HH:mm");
        }
    }

    function buildMonthCells(year, month) {
        const first = new Date(year, month, 1);
        const startOffset = (first.getDay() + 6) % 7; // Monday-first
        const total = root.daysInMonth(year, month);
        const cells = [];
        for (let index = 0; index < startOffset; index++)
            cells.push({ day: 0, inMonth: false, date: null });
        for (let day = 1; day <= total; day++) {
            const date = new Date(year, month, day);
            cells.push({
                day: day,
                inMonth: true,
                date: date,
                isToday: root.sameDay(date, root.today),
                isSelected: root.sameDay(date, root.selectedDate),
                isWeekend: date.getDay() === 0 || date.getDay() === 6,
            });
        }
        while (cells.length % 7 !== 0)
            cells.push({ day: 0, inMonth: false, date: null });
        while (cells.length < 42)
            cells.push({ day: 0, inMonth: false, date: null });
        return cells;
    }

    function buildWeekDays(anchor) {
        const day = (anchor.getDay() + 6) % 7; // Mon=0
        const monday = new Date(anchor.getFullYear(), anchor.getMonth(), anchor.getDate() - day);
        const days = [];
        for (let index = 0; index < 7; index++) {
            const date = new Date(monday.getFullYear(), monday.getMonth(), monday.getDate() + index);
            days.push({
                date: date,
                label: Qt.formatDate(date, "ddd"),
                day: date.getDate(),
                isToday: root.sameDay(date, root.today),
                isSelected: root.sameDay(date, root.selectedDate),
            });
        }
        return days;
    }

    function weekNumber(date) {
        const target = new Date(date.valueOf());
        const dayNr = (date.getDay() + 6) % 7;
        target.setDate(target.getDate() - dayNr + 3);
        const firstThursday = target.valueOf();
        target.setMonth(0, 1);
        if (target.getDay() !== 4)
            target.setMonth(0, 1 + ((4 - target.getDay()) + 7) % 7);
        return 1 + Math.ceil((firstThursday - target) / 604800000);
    }

    onVisibleChanged: {
        if (!root.visible)
            focusGrab.active = false;
    }

    HyprlandFocusGrab {
        id: focusGrab

        windows: [root]

        onCleared: root.visible = false
    }

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
        onDateChanged: root.clockTick++
    }

    Timer {
        interval: 30000
        running: root.visible
        repeat: true
        onTriggered: root.clockTick++
    }

    Rectangle {
        id: panelShadow

        width: parent.width
        height: panel.implicitHeight
        radius: Colors.pillRadius
        color: "#000000"
        opacity: 0.22
        anchors.top: panel.top
        anchors.topMargin: 6
        anchors.horizontalCenter: panel.horizontalCenter
    }

    Rectangle {
        id: panel

        width: parent.width
        implicitHeight: body.implicitHeight + 28
        radius: Colors.pillRadius
        color: Qt.rgba(Colors.background.r, Colors.background.g, Colors.background.b, 0.97)
        border.width: 1
        border.color: Qt.rgba(Colors.foreground.r, Colors.foreground.g, Colors.foreground.b, 0.08)

        Rectangle {
            anchors {
                top: parent.top
                left: parent.left
                right: parent.right
                leftMargin: Colors.pillRadius
                rightMargin: Colors.pillRadius
            }
            height: 1
            color: Qt.rgba(Colors.foreground.r, Colors.foreground.g, Colors.foreground.b, 0.06)
        }

        Column {
            id: body

            anchors {
                fill: parent
                margins: 14
            }
            spacing: 12

            // Hero: today
            Row {
                width: parent.width
                spacing: 12

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Qt.formatDate(root.today, "d")
                    color: Colors.accent
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 52
                    font.weight: Font.DemiBold
                }

                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 64
                    spacing: 2

                    Text {
                        width: parent.width
                        text: Qt.formatDate(root.today, "dddd")
                        color: Colors.foreground
                        font.pixelSize: 16
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                    }

                    Text {
                        width: parent.width
                        text: Qt.formatDate(root.today, "MMMM yyyy") + " · W" + root.weekNumber(root.today)
                        color: Colors.foregroundDim
                        font.pixelSize: 11
                        elide: Text.ElideRight
                    }

                    Text {
                        width: parent.width
                        text: "Day " + root.dayOfYear + " / " + root.yearDays
                        color: Colors.foregroundDim
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 10
                    }
                }
            }

            // Year progress
            Item {
                width: parent.width
                height: 8

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width
                    height: 4
                    radius: 2
                    color: Qt.rgba(Colors.foreground.r, Colors.foreground.g, Colors.foreground.b, 0.08)

                    Rectangle {
                        width: parent.width * Math.max(0.02, Math.min(1, root.yearProgress))
                        height: parent.height
                        radius: parent.radius
                        color: Colors.accent
                    }
                }
            }

            // Shared Telemetry weather + clocks (no extra API call)
            Row {
                width: parent.width
                spacing: 8

                Rectangle {
                    width: (parent.width - parent.spacing) / 2
                    radius: 12
                    color: Colors.backgroundAlt1
                    implicitHeight: weatherCol.implicitHeight + 20

                    Column {
                        id: weatherCol

                        anchors {
                            fill: parent
                            margins: 10
                        }
                        spacing: 4

                        Text {
                            text: "WEATHER"
                            color: Colors.foregroundDim
                            font.pixelSize: 9
                            font.weight: Font.Medium
                            font.letterSpacing: 0.4
                        }

                        Text {
                            visible: root.hasWeather
                            text: Telemetry.weather.replace("°C", "°")
                                + (Telemetry.weatherCondition !== "" ? " · " + Telemetry.weatherCondition : "")
                            color: Colors.cyan
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                            wrapMode: Text.Wrap
                            width: parent.width
                        }

                        Text {
                            visible: !root.hasWeather
                            text: "Waiting for sample"
                            color: Colors.foregroundDim
                            font.pixelSize: 11
                        }

                        Text {
                            visible: Telemetry.weatherSunrise !== "" || Telemetry.weatherSunset !== ""
                            text: "󰖜 " + (Telemetry.weatherSunrise || "—")
                                + "   󰖛 " + (Telemetry.weatherSunset || "—")
                            color: Colors.foregroundDim
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 10
                        }
                    }
                }

                Rectangle {
                    width: (parent.width - parent.spacing) / 2
                    radius: 12
                    color: Colors.backgroundAlt1
                    implicitHeight: clocksCol.implicitHeight + 20

                    Column {
                        id: clocksCol

                        anchors {
                            fill: parent
                            margins: 10
                        }
                        spacing: 6

                        Text {
                            text: "CLOCKS"
                            color: Colors.foregroundDim
                            font.pixelSize: 9
                            font.weight: Font.Medium
                            font.letterSpacing: 0.4
                        }

                        Row {
                            width: parent.width
                            spacing: 8

                            Column {
                                width: (parent.width - parent.spacing) / 2
                                spacing: 1

                                Text {
                                    text: "Local"
                                    color: Colors.foregroundDim
                                    font.pixelSize: 9
                                }

                                Text {
                                    text: root.localTime
                                    color: Colors.foreground
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 13
                                    font.weight: Font.DemiBold
                                }
                            }

                            Column {
                                width: (parent.width - parent.spacing) / 2
                                spacing: 1

                                Text {
                                    text: "UTC"
                                    color: Colors.foregroundDim
                                    font.pixelSize: 9
                                }

                                Text {
                                    text: root.utcTime
                                    color: Colors.lavender
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 13
                                    font.weight: Font.DemiBold
                                }
                            }
                        }
                    }
                }
            }

            // Selected day
            Rectangle {
                width: parent.width
                radius: 12
                color: Colors.backgroundAlt1
                implicitHeight: selectedRow.implicitHeight + 20

                Row {
                    id: selectedRow

                    anchors {
                        fill: parent
                        margins: 10
                    }
                    spacing: 10

                    Column {
                        width: parent.width - copyChip.width - parent.spacing
                        spacing: 2
                        anchors.verticalCenter: parent.verticalCenter

                        Text {
                            text: "SELECTED"
                            color: Colors.foregroundDim
                            font.pixelSize: 9
                            font.weight: Font.Medium
                            font.letterSpacing: 0.4
                        }

                        Text {
                            width: parent.width
                            text: Qt.formatDate(root.selectedDate, "ddd, d MMM yyyy")
                            color: Colors.foreground
                            font.pixelSize: 13
                            font.weight: Font.DemiBold
                            elide: Text.ElideRight
                        }

                        Text {
                            width: parent.width
                            text: root.selectedRelative + " · " + root.selectedIso
                            color: Colors.foregroundDim
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 11
                            elide: Text.ElideRight
                        }
                    }

                    Item {
                        id: copyChip

                        width: 56
                        height: 34
                        anchors.verticalCenter: parent.verticalCenter

                        Rectangle {
                            anchors.fill: parent
                            radius: 17
                            color: copyMouse.containsMouse
                                ? Qt.rgba(Colors.cyan.r, Colors.cyan.g, Colors.cyan.b, 0.18)
                                : Qt.rgba(Colors.foreground.r, Colors.foreground.g, Colors.foreground.b, 0.05)
                        }

                        Text {
                            anchors.centerIn: parent
                            text: "Copy"
                            color: Colors.cyan
                            font.pixelSize: 11
                            font.weight: Font.DemiBold
                        }

                        MouseArea {
                            id: copyMouse

                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.copySelected()
                        }
                    }
                }
            }

            // This week
            Column {
                width: parent.width
                spacing: 8

                Text {
                    text: "THIS WEEK"
                    color: Colors.foregroundDim
                    font.pixelSize: 10
                    font.weight: Font.Medium
                    font.letterSpacing: 0.5
                }

                Row {
                    width: parent.width
                    spacing: 6

                    Repeater {
                        model: root.weekDays

                        Item {
                            required property var modelData

                            width: (parent.width - parent.spacing * 6) / 7
                            height: 52

                            Rectangle {
                                anchors.fill: parent
                                radius: 10
                                color: modelData.isSelected
                                    ? Qt.rgba(Colors.accent.r, Colors.accent.g, Colors.accent.b, 0.18)
                                    : Qt.rgba(Colors.foreground.r, Colors.foreground.g, Colors.foreground.b, 0.04)
                                border.width: modelData.isToday ? 1 : 0
                                border.color: Qt.rgba(Colors.accent.r, Colors.accent.g, Colors.accent.b, 0.35)
                            }

                            Column {
                                anchors.centerIn: parent
                                spacing: 2

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: modelData.label.charAt(0)
                                    color: modelData.isSelected || modelData.isToday ? Colors.accent : Colors.foregroundDim
                                    font.pixelSize: 10
                                    font.weight: Font.Medium
                                }

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: modelData.day
                                    color: Colors.foreground
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 14
                                    font.weight: Font.DemiBold
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.selectDay(modelData.date)
                            }
                        }
                    }
                }
            }

            Rectangle {
                width: parent.width
                height: 1
                color: Qt.rgba(Colors.foreground.r, Colors.foreground.g, Colors.foreground.b, 0.06)
            }

            // Month header
            Row {
                width: parent.width
                spacing: 8

                Text {
                    width: parent.width - 108
                    anchors.verticalCenter: parent.verticalCenter
                    text: Qt.formatDate(root.viewDate, "MMMM yyyy")
                    color: Colors.foreground
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                }

                Item {
                    width: 28
                    height: 28

                    Text {
                        anchors.centerIn: parent
                        text: "󰅁"
                        color: prevMouse.containsMouse ? Colors.foreground : Colors.foregroundDim
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 14
                    }

                    MouseArea {
                        id: prevMouse

                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.shiftMonth(-1)
                    }
                }

                Item {
                    width: 28
                    height: 28

                    Text {
                        anchors.centerIn: parent
                        text: "󰅂"
                        color: nextMouse.containsMouse ? Colors.foreground : Colors.foregroundDim
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 14
                    }

                    MouseArea {
                        id: nextMouse

                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.shiftMonth(1)
                    }
                }

                Item {
                    width: 36
                    height: 28

                    Rectangle {
                        anchors.fill: parent
                        radius: 8
                        color: todayMouse.containsMouse
                            ? Qt.rgba(Colors.accent.r, Colors.accent.g, Colors.accent.b, 0.16)
                            : Qt.rgba(Colors.foreground.r, Colors.foreground.g, Colors.foreground.b, 0.05)
                    }

                    Text {
                        anchors.centerIn: parent
                        text: "Today"
                        color: Colors.accent
                        font.pixelSize: 9
                        font.weight: Font.DemiBold
                    }

                    MouseArea {
                        id: todayMouse

                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.goToday()
                    }
                }
            }

            Row {
                width: parent.width
                spacing: 0

                Repeater {
                    model: ["Mo", "Tu", "We", "Th", "Fr", "Sa", "Su"]

                    Text {
                        required property string modelData

                        width: parent.width / 7
                        horizontalAlignment: Text.AlignHCenter
                        text: modelData
                        color: Colors.foregroundDim
                        font.pixelSize: 10
                        font.weight: Font.Medium
                    }
                }
            }

            Grid {
                width: parent.width
                columns: 7
                rowSpacing: 2
                columnSpacing: 0

                Repeater {
                    model: root.monthCells

                    Item {
                        required property var modelData

                        width: parent.width / 7
                        height: 34

                        Rectangle {
                            anchors.centerIn: parent
                            width: 30
                            height: 30
                            radius: 10
                            visible: modelData.inMonth
                            color: {
                                if (modelData.isSelected)
                                    return Qt.rgba(Colors.accent.r, Colors.accent.g, Colors.accent.b, 0.22);
                                if (dayMouse.containsMouse)
                                    return Qt.rgba(Colors.foreground.r, Colors.foreground.g, Colors.foreground.b, 0.08);
                                return "transparent";
                            }
                            border.width: modelData.isToday ? 1 : 0
                            border.color: Colors.accent
                        }

                        Text {
                            anchors.centerIn: parent
                            visible: modelData.inMonth
                            text: modelData.day
                            color: {
                                if (modelData.isSelected)
                                    return Colors.accent;
                                if (modelData.isWeekend)
                                    return Colors.foregroundDim;
                                return Colors.foreground;
                            }
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 12
                            font.weight: modelData.isToday || modelData.isSelected ? Font.DemiBold : Font.Medium
                        }

                        MouseArea {
                            id: dayMouse

                            anchors.fill: parent
                            enabled: modelData.inMonth
                            hoverEnabled: modelData.inMonth
                            cursorShape: modelData.inMonth ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: root.selectDay(modelData.date)
                        }
                    }
                }
            }
        }
    }
}
