import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.config

Rectangle {
    id: root

    property real uiScale: 1.0
    property int displayYear: new Date().getFullYear()
    property int displayMonth: new Date().getMonth() // 0..11

    SystemClock {
        id: dayClock
        precision: SystemClock.Hours
    }

    readonly property date todayDate: dayClock.date
    readonly property int todayYear: todayDate.getFullYear()
    readonly property int todayMonth: todayDate.getMonth()
    readonly property int todayDay: todayDate.getDate()
    readonly property bool isCurrentMonth: displayYear === todayYear && displayMonth === todayMonth

    readonly property var monthNames: [
        "January", "February", "March", "April", "May", "June",
        "July", "August", "September", "October", "November", "December"
    ]

    readonly property var weekdayLabels: ["Mo", "Tu", "We", "Th", "Fr", "Sa", "Su"]

    function stepMonth(delta) {
        let m = displayMonth + delta;
        let y = displayYear;
        while (m < 0) {
            m += 12;
            y--;
        }
        while (m > 11) {
            m -= 12;
            y++;
        }
        displayYear = y;
        displayMonth = m;
    }

    function jumpToday() {
        const now = new Date();
        displayYear = now.getFullYear();
        displayMonth = now.getMonth();
    }

    function isoWeekNumber(year, month, day) {
        const d = new Date(Date.UTC(year, month, day));
        const dayNum = d.getUTCDay() || 7;
        d.setUTCDate(d.getUTCDate() + 4 - dayNum);
        const yearStart = new Date(Date.UTC(d.getUTCFullYear(), 0, 1));
        return Math.ceil((((d - yearStart) / 86400000) + 1) / 7);
    }

    // Build 6 weeks x 7 days (Monday-first), plus ISO week number for each row
    readonly property var calendarWeeks: {
        const y = displayYear;
        const m = displayMonth;
        const tY = todayYear;
        const tM = todayMonth;
        const tD = todayDay;

        const firstOfMonth = new Date(y, m, 1);
        const startOffset = (firstOfMonth.getDay() + 6) % 7; // Mon=0 .. Sun=6
        const gridStart = new Date(y, m, 1 - startOffset);

        const weeks = [];
        for (let w = 0; w < 6; w++) {
            const days = [];
            let rowWeekNum = 0;
            let hasCurrentMonth = false;
            for (let d = 0; d < 7; d++) {
                const cellDate = new Date(gridStart.getFullYear(), gridStart.getMonth(), gridStart.getDate() + w * 7 + d);
                const cy = cellDate.getFullYear();
                const cm = cellDate.getMonth();
                const cd = cellDate.getDate();
                if (d === 0)
                    rowWeekNum = isoWeekNumber(cy, cm, cd);
                const inMonth = (cy === y && cm === m);
                if (inMonth)
                    hasCurrentMonth = true;
                days.push({
                    day: cd,
                    inMonth: inMonth,
                    isToday: (cy === tY && cm === tM && cd === tD),
                    isWeekend: d >= 5
                });
            }
            // Hide a trailing 6th row that belongs completely to next month
            if (w === 5 && !hasCurrentMonth)
                continue;
            weeks.push({
                weekNum: rowWeekNum,
                days: days
            });
        }
        return weeks;
    }

    implicitHeight: calCol.implicitHeight + Math.round(20 * uiScale)
    radius: Math.round((Theme.radius + 2) * uiScale)
    color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.72)
    border.width: 1
    border.color: Qt.rgba(Theme.muted.r, Theme.muted.g, Theme.muted.b, 0.45)

    ColumnLayout {
        id: calCol
        anchors {
            left: parent.left
            right: parent.right
            top: parent.top
            margins: Math.round(10 * root.uiScale)
        }
        spacing: Math.round(6 * root.uiScale)

        // Month header + navigation
        RowLayout {
            Layout.fillWidth: true
            spacing: Math.round(6 * root.uiScale)

            Text {
                text: "󰃭"
                color: Theme.accent
                font {
                    family: Theme.fontFamily
                    pixelSize: Math.round((Theme.fontSize + 1) * root.uiScale)
                }
            }

            Text {
                Layout.fillWidth: true
                text: root.monthNames[root.displayMonth] + " " + root.displayYear
                color: Theme.blue
                elide: Text.ElideRight
                font {
                    family: Theme.fontFamily
                    pixelSize: Math.round((Theme.fontSize + 1) * root.uiScale)
                    bold: true
                }
            }

            // "Today" jump button when browsing another month
            Rectangle {
                visible: !root.isCurrentMonth
                implicitHeight: Math.round(24 * root.uiScale)
                implicitWidth: todayBtnLbl.implicitWidth + Math.round(14 * root.uiScale)
                radius: Math.round(5 * root.uiScale)
                color: todayHover.hovered ? Theme.accent : Theme.bg
                border.width: 1
                border.color: Theme.accent

                Text {
                    id: todayBtnLbl
                    anchors.centerIn: parent
                    text: "Today"
                    color: todayHover.hovered ? Theme.bg : Theme.accent
                    font {
                        family: Theme.fontFamily
                        pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                        bold: true
                    }
                }

                HoverHandler {
                    id: todayHover
                    cursorShape: Qt.PointingHandCursor
                }

                TapHandler {
                    acceptedButtons: Qt.LeftButton
                    onTapped: root.jumpToday()
                }
            }

            // Previous month
            Rectangle {
                implicitWidth: Math.round(26 * root.uiScale)
                implicitHeight: Math.round(24 * root.uiScale)
                radius: Math.round(5 * root.uiScale)
                color: prevHover.hovered ? Theme.muted : Theme.bg

                Text {
                    anchors.centerIn: parent
                    text: "‹"
                    color: Theme.fg
                    font {
                        family: Theme.fontFamily
                        pixelSize: Math.round((Theme.fontSize + 2) * root.uiScale)
                        bold: true
                    }
                }

                HoverHandler {
                    id: prevHover
                    cursorShape: Qt.PointingHandCursor
                }

                TapHandler {
                    acceptedButtons: Qt.LeftButton
                    onTapped: root.stepMonth(-1)
                }
            }

            // Next month
            Rectangle {
                implicitWidth: Math.round(26 * root.uiScale)
                implicitHeight: Math.round(24 * root.uiScale)
                radius: Math.round(5 * root.uiScale)
                color: nextHover.hovered ? Theme.muted : Theme.bg

                Text {
                    anchors.centerIn: parent
                    text: "›"
                    color: Theme.fg
                    font {
                        family: Theme.fontFamily
                        pixelSize: Math.round((Theme.fontSize + 2) * root.uiScale)
                        bold: true
                    }
                }

                HoverHandler {
                    id: nextHover
                    cursorShape: Qt.PointingHandCursor
                }

                TapHandler {
                    acceptedButtons: Qt.LeftButton
                    onTapped: root.stepMonth(1)
                }
            }
        }

        // Weekday labels row
        RowLayout {
            Layout.fillWidth: true
            spacing: Math.round(2 * root.uiScale)

            // Week number column header
            Text {
                visible: Config.bar.showWeekNumber
                Layout.preferredWidth: Math.round(30 * root.uiScale)
                horizontalAlignment: Text.AlignHCenter
                text: Config.bar.weekPrefix.replace(/\.$/, "") || "v"
                color: Theme.muted
                font {
                    family: Theme.fontFamily
                    pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                    bold: true
                }
            }

            Repeater {
                model: root.weekdayLabels

                Text {
                    required property string modelData
                    required property int index
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    text: modelData
                    color: index >= 5 ? Qt.rgba(Theme.blue.r, Theme.blue.g, Theme.blue.b, 0.72) : Theme.muted
                    font {
                        family: Theme.fontFamily
                        pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                        bold: true
                    }
                }
            }
        }

        // Week rows
        Repeater {
            model: root.calendarWeeks

            RowLayout {
                id: weekRow
                required property var modelData
                Layout.fillWidth: true
                spacing: Math.round(2 * root.uiScale)

                // ISO week number
                Text {
                    visible: Config.bar.showWeekNumber
                    Layout.preferredWidth: Math.round(30 * root.uiScale)
                    horizontalAlignment: Text.AlignHCenter
                    text: String(weekRow.modelData.weekNum)
                    color: Theme.muted
                    font {
                        family: Theme.fontFamily
                        pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                    }
                }

                Repeater {
                    model: weekRow.modelData.days

                    Rectangle {
                        id: dayCell
                        required property var modelData
                        Layout.fillWidth: true
                        implicitHeight: Math.round(26 * root.uiScale)
                        radius: Math.round(6 * root.uiScale)
                        color: modelData.isToday
                            ? Theme.accent
                            : "transparent"

                        Text {
                            anchors.centerIn: parent
                            text: String(dayCell.modelData.day)
                            color: {
                                if (dayCell.modelData.isToday)
                                    return Theme.bg;
                                if (!dayCell.modelData.inMonth)
                                    return Qt.rgba(Theme.muted.r, Theme.muted.g, Theme.muted.b, 0.55);
                                if (dayCell.modelData.isWeekend)
                                    return Theme.blue;
                                return Theme.fg;
                            }
                            font {
                                family: Theme.fontFamily
                                pixelSize: Math.round(Theme.fontSize * root.uiScale)
                                bold: dayCell.modelData.isToday
                            }
                        }
                    }
                }
            }
        }
    }

    // Allow scrolling the mouse wheel over the calendar to browse months
    WheelHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: event => {
            if (event.angleDelta.y !== 0)
                root.stepMonth(event.angleDelta.y > 0 ? -1 : 1);
        }
    }
}
