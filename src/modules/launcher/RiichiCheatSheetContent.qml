import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services
import "RiichiYaku.js" as Riichi

Rectangle {
    id: root

    property real uiScale: 1.0
    property bool isPoppedOut: false
    property string expandedId: ""

    signal closeRequested()
    signal popOutToggled()

    function focusKeyboard() {
        keyTarget.forceActiveFocus();
    }

    function resetScroll() {
        expandedId = "";
        sheetFlick.contentY = 0;
    }

    function setFilter(f) {
        ShellState.yakuSheetFilter = f;
        expandedId = "";
        sheetFlick.contentY = 0;
    }

    function scrollBy(deltaPx) {
        const maxScroll = Math.max(0, sheetFlick.contentHeight - sheetFlick.height);
        sheetFlick.contentY = Math.max(0, Math.min(maxScroll, sheetFlick.contentY + deltaPx));
    }

    function tierColor(tier) {
        if (tier === "yakuman")
            return Theme.red;
        if (tier === "6" || tier === "special")
            return Theme.yellow;
        if (tier === "3")
            return Theme.green;
        if (tier === "2")
            return Theme.accent;
        return Theme.blue;
    }

    function tileSuitColor(suit) {
        if (suit === "m" || suit === "dragon-red")
            return Theme.red;
        if (suit === "p")
            return Theme.accent;
        if (suit === "s" || suit === "dragon-green")
            return Theme.green;
        if (suit === "dragon-white")
            return "#e2e8f0";
        return Theme.blue;
    }

    function compactBadge(item) {
        if (item.category === "term")
            return "RULE";
        if (item.id === "yaku-scoring")
            return "POINTS";
        if (item.id === "yaku-nagashi")
            return "MANGAN";
        if (item.hanClosed >= 26)
            return "2× YAKUMAN";
        if (item.hanClosed >= 13)
            return item.hanOpen > 0 ? "Open/Closed" : "Closed only";
        if (item.hanOpen === 0)
            return "Closed only";
        if (item.hanOpen === item.hanClosed)
            return "Open / Closed";
        return item.hanClosed + " closed · " + item.hanOpen + " open";
    }

    readonly property var filterOptions: [
        { id: "all", label: "All", keyHint: "0" },
        { id: "1", label: "1 Han", keyHint: "1" },
        { id: "2", label: "2 Han", keyHint: "2" },
        { id: "36", label: "3–6 Han", keyHint: "3" },
        { id: "yakuman", label: "Yakuman", keyHint: "4" },
        { id: "open", label: "Open Hand OK", keyHint: "o" },
        { id: "closed", label: "Closed Only", keyHint: "c" },
        { id: "rules", label: "Rules & Terms", keyHint: "r" }
    ]

    readonly property var sections: {
        const defs = [
            { key: "1", title: "1 HAN", tier: "1" },
            { key: "2", title: "2 HAN", tier: "2" },
            { key: "3", title: "3 HAN", tier: "3" },
            { key: "6", title: "6 HAN", tier: "6" },
            { key: "yakuman", title: "YAKUMAN (13 HAN / LIMIT)", tier: "yakuman" },
            { key: "special", title: "SPECIAL & SCORING", tier: "special" },
            { key: "term", title: "RULES, WAITS & TERMINOLOGY", tier: "term" }
        ];

        const f = ShellState.yakuSheetFilter || "all";
        const out = [];

        for (let s = 0; s < defs.length; s++) {
            const def = defs[s];
            const items = [];
            for (let i = 0; i < Riichi.YAKU.length; i++) {
                const it = Riichi.YAKU[i];
                if (it.tier !== def.key)
                    continue;
                if (f === "1" && it.tier !== "1")
                    continue;
                if (f === "2" && it.tier !== "2")
                    continue;
                if (f === "36" && it.tier !== "3" && it.tier !== "6")
                    continue;
                if (f === "yakuman" && it.tier !== "yakuman")
                    continue;
                if (f === "open" && (it.category !== "yaku" || it.hanOpen <= 0))
                    continue;
                if (f === "closed" && (it.category !== "yaku" || it.hanOpen !== 0))
                    continue;
                if (f === "rules" && it.category !== "term" && it.category !== "special")
                    continue;
                if (f === "all" && it.category === "term")
                    continue;

                items.push({
                    item: it,
                    badge: compactBadge(it),
                    tileGroups: Riichi.parseTileGroups(it.example)
                });
            }
            if (items.length > 0) {
                out.push({
                    title: def.title,
                    tier: def.tier,
                    items: items
                });
            }
        }
        return out;
    }

    color: Theme.bg
    radius: isPoppedOut ? 0 : Math.round((Theme.radius + 6) * uiScale)
    border.width: isPoppedOut ? 0 : 1
    border.color: Theme.muted

    MouseArea {
        anchors.fill: parent
        onClicked: keyTarget.forceActiveFocus()
    }

    // Keyboard controller
    Item {
        id: keyTarget
        anchors.fill: parent
        focus: true

        Keys.onPressed: event => {
            const key = event.key;
            const ctrl = (event.modifiers & Qt.ControlModifier) !== 0;
            const shift = (event.modifiers & Qt.ShiftModifier) !== 0;

            if (key === Qt.Key_Escape || key === Qt.Key_Q) {
                root.closeRequested();
                event.accepted = true;
                return;
            }
            if (key === Qt.Key_P) {
                root.popOutToggled();
                event.accepted = true;
                return;
            }
            if (key === Qt.Key_J || key === Qt.Key_Down) {
                root.scrollBy(Math.round(90 * root.uiScale));
                event.accepted = true;
                return;
            }
            if (key === Qt.Key_K || key === Qt.Key_Up) {
                root.scrollBy(-Math.round(90 * root.uiScale));
                event.accepted = true;
                return;
            }
            if ((ctrl && key === Qt.Key_D) || key === Qt.Key_PageDown || key === Qt.Key_Space) {
                root.scrollBy(Math.round(sheetFlick.height * 0.65));
                event.accepted = true;
                return;
            }
            if ((ctrl && key === Qt.Key_U) || key === Qt.Key_PageUp) {
                root.scrollBy(-Math.round(sheetFlick.height * 0.65));
                event.accepted = true;
                return;
            }
            if (key === Qt.Key_G && !shift) {
                sheetFlick.contentY = 0;
                event.accepted = true;
                return;
            }
            if (key === Qt.Key_G && shift) {
                sheetFlick.contentY = Math.max(0, sheetFlick.contentHeight - sheetFlick.height);
                event.accepted = true;
                return;
            }
            if (key === Qt.Key_0) {
                root.setFilter("all");
                event.accepted = true;
                return;
            }
            if (key === Qt.Key_1) {
                root.setFilter("1");
                event.accepted = true;
                return;
            }
            if (key === Qt.Key_2) {
                root.setFilter("2");
                event.accepted = true;
                return;
            }
            if (key === Qt.Key_3) {
                root.setFilter("36");
                event.accepted = true;
                return;
            }
            if (key === Qt.Key_4) {
                root.setFilter("yakuman");
                event.accepted = true;
                return;
            }
            if (key === Qt.Key_O) {
                root.setFilter("open");
                event.accepted = true;
                return;
            }
            if (key === Qt.Key_C) {
                root.setFilter("closed");
                event.accepted = true;
                return;
            }
            if (key === Qt.Key_R) {
                root.setFilter("rules");
                event.accepted = true;
                return;
            }
        }
    }

    ColumnLayout {
        anchors {
            fill: parent
            margins: Math.round(16 * root.uiScale)
        }
        spacing: Math.round(10 * root.uiScale)

        // --- Sticky Header ---
        RowLayout {
            Layout.fillWidth: true
            spacing: Math.round(10 * root.uiScale)

            Text {
                text: "麻"
                color: Theme.green
                font {
                    family: Theme.fontFamily
                    pixelSize: Math.round((Theme.fontSize + 8) * root.uiScale)
                    bold: true
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: Math.round(3 * root.uiScale)

                Text {
                    Layout.fillWidth: true
                    text: "Riichi Mahjong — Yaku Cheat Sheet"
                    color: Theme.blue
                    elide: Text.ElideRight
                    font {
                        family: Theme.fontFamily
                        pixelSize: Math.round((Theme.fontSize + 6) * root.uiScale)
                        bold: true
                    }
                }

                Text {
                    Layout.fillWidth: true
                    text: "Mangan 8k/12k  ·  Haneman 12k/18k  ·  Baiman 16k/24k  ·  Sanbaiman 24k/36k  ·  Yakuman 32k/48k"
                    color: Theme.yellow
                    elide: Text.ElideRight
                    font {
                        family: Theme.fontFamily
                        pixelSize: Math.round(Theme.fontSize * root.uiScale)
                        bold: true
                    }
                }
            }

            // Pop Out / Dock Window Toggle
            Rectangle {
                implicitHeight: Math.round(34 * root.uiScale)
                implicitWidth: popRow.implicitWidth + Math.round(20 * root.uiScale)
                radius: Math.round(6 * root.uiScale)
                color: popHover.hovered
                    ? Theme.accent
                    : (root.isPoppedOut
                        ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16)
                        : Theme.surface)
                border.width: 1
                border.color: Theme.accent

                RowLayout {
                    id: popRow
                    anchors.centerIn: parent
                    spacing: Math.round(6 * root.uiScale)

                    Text {
                        text: root.isPoppedOut ? "󰘖" : "󰏌"
                        color: popHover.hovered ? Theme.bg : Theme.accent
                        font {
                            family: Theme.fontFamily
                            pixelSize: Math.round((Theme.fontSize + 1) * root.uiScale)
                        }
                    }

                    Text {
                        text: root.isPoppedOut ? "Dock" : "Pop Out"
                        color: popHover.hovered ? Theme.bg : Theme.accent
                        font {
                            family: Theme.fontFamily
                            pixelSize: Math.round(Theme.fontSize * root.uiScale)
                            bold: true
                        }
                    }
                }

                HoverHandler {
                    id: popHover
                    cursorShape: Qt.PointingHandCursor
                }

                TapHandler {
                    acceptedButtons: Qt.LeftButton
                    onTapped: root.popOutToggled()
                }
            }

            // Close button
            Rectangle {
                implicitWidth: Math.round(34 * root.uiScale)
                implicitHeight: Math.round(34 * root.uiScale)
                radius: Math.round(6 * root.uiScale)
                color: closeHover.hovered ? Theme.muted : Theme.surface

                Text {
                    anchors.centerIn: parent
                    text: "󰅖"
                    color: Theme.fg
                    font {
                        family: Theme.fontFamily
                        pixelSize: Math.round((Theme.fontSize + 2) * root.uiScale)
                    }
                }

                HoverHandler {
                    id: closeHover
                    cursorShape: Qt.PointingHandCursor
                }

                TapHandler {
                    acceptedButtons: Qt.LeftButton
                    onTapped: root.closeRequested()
                }
            }
        }

        // --- Filter Pills Bar ---
        Flow {
            Layout.fillWidth: true
            spacing: Math.round(8 * root.uiScale)

            Repeater {
                model: root.filterOptions

                Rectangle {
                    id: fPill
                    required property var modelData
                    readonly property bool active: (ShellState.yakuSheetFilter || "all") === modelData.id

                    implicitHeight: Math.round(32 * root.uiScale)
                    implicitWidth: fRow.implicitWidth + Math.round(20 * root.uiScale)
                    radius: Math.round(6 * root.uiScale)
                    color: active
                        ? Theme.accent
                        : (fHover.hovered ? Theme.muted : Theme.surface)

                    RowLayout {
                        id: fRow
                        anchors.centerIn: parent
                        spacing: Math.round(7 * root.uiScale)

                        Text {
                            text: fPill.modelData.label
                            color: fPill.active ? Theme.bg : Theme.fg
                            font {
                                family: Theme.fontFamily
                                pixelSize: Math.round(Theme.fontSize * root.uiScale)
                                bold: true
                            }
                        }

                        Text {
                            text: fPill.modelData.keyHint
                            color: fPill.active ? Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, 0.72) : Theme.muted
                            font {
                                family: Theme.fontFamily
                                pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                                bold: true
                            }
                        }
                    }

                    HoverHandler {
                        id: fHover
                        cursorShape: Qt.PointingHandCursor
                    }

                    TapHandler {
                        acceptedButtons: Qt.LeftButton
                        onTapped: root.setFilter(fPill.modelData.id)
                    }
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 1
            color: Theme.muted
            opacity: 0.45
        }

        // --- Scrollable Multi-Column Yaku Grid ---
        Flickable {
            id: sheetFlick
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            contentWidth: width
            contentHeight: sectionsCol.implicitHeight
            boundsBehavior: Flickable.StopAtBounds

            ColumnLayout {
                id: sectionsCol
                width: sheetFlick.width
                spacing: Math.round(14 * root.uiScale)

                Repeater {
                    model: root.sections

                    ColumnLayout {
                        id: secBlock
                        required property var modelData
                        readonly property color secAccent: root.tierColor(modelData.tier)

                        Layout.fillWidth: true
                        spacing: Math.round(8 * root.uiScale)

                        // Section Header
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Math.round(8 * root.uiScale)

                            Rectangle {
                                implicitWidth: Math.round(4 * root.uiScale)
                                implicitHeight: Math.round(16 * root.uiScale)
                                radius: Math.round(2 * root.uiScale)
                                color: secBlock.secAccent
                            }

                            Text {
                                text: secBlock.modelData.title
                                color: secBlock.secAccent
                                font {
                                    family: Theme.fontFamily
                                    pixelSize: Math.round((Theme.fontSize + 2) * root.uiScale)
                                    bold: true
                                }
                            }

                            Text {
                                text: "(" + secBlock.modelData.items.length + ")"
                                color: Theme.muted
                                font {
                                    family: Theme.fontFamily
                                    pixelSize: Math.round(Theme.fontSize * root.uiScale)
                                }
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: 1
                                color: secBlock.secAccent
                                opacity: 0.25
                            }
                        }

                        // Responsive 3-column / 2-column / 1-column grid
                        GridLayout {
                            Layout.fillWidth: true
                            columns: sheetFlick.width >= Math.round(1220 * root.uiScale)
                                ? 3
                                : (sheetFlick.width >= Math.round(760 * root.uiScale) ? 2 : 1)
                            columnSpacing: Math.round(10 * root.uiScale)
                            rowSpacing: Math.round(10 * root.uiScale)

                            Repeater {
                                model: secBlock.modelData.items

                                Rectangle {
                                    id: yCard
                                    required property var modelData
                                    readonly property var yaku: modelData.item
                                    readonly property bool expanded: root.expandedId === yaku.id
                                    readonly property color accent: root.tierColor(yaku.tier)

                                    Layout.fillWidth: true
                                    Layout.alignment: Qt.AlignTop
                                    implicitHeight: yCardCol.implicitHeight + Math.round(22 * root.uiScale)
                                    radius: Math.round(Theme.radius * root.uiScale)
                                    color: expanded
                                        ? Theme.surface
                                        : (yCardHover.hovered
                                            ? Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.9)
                                            : Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.58))
                                    border.width: 1
                                    border.color: expanded
                                        ? accent
                                        : Qt.rgba(Theme.muted.r, Theme.muted.g, Theme.muted.b, 0.35)

                                    HoverHandler {
                                        id: yCardHover
                                        cursorShape: Qt.PointingHandCursor
                                    }

                                    TapHandler {
                                        acceptedButtons: Qt.LeftButton
                                        onTapped: root.expandedId = (root.expandedId === yCard.yaku.id ? "" : yCard.yaku.id)
                                    }

                                    ColumnLayout {
                                        id: yCardCol
                                        anchors {
                                            left: parent.left
                                            right: parent.right
                                            top: parent.top
                                            margins: Math.round(11 * root.uiScale)
                                        }
                                        spacing: Math.round(8 * root.uiScale)

                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: Math.round(9 * root.uiScale)

                                            Rectangle {
                                                implicitWidth: Math.round(32 * root.uiScale)
                                                implicitHeight: Math.round(32 * root.uiScale)
                                                radius: Math.round(6 * root.uiScale)
                                                color: Qt.rgba(yCard.accent.r, yCard.accent.g, yCard.accent.b, 0.16)

                                                Text {
                                                    anchors.centerIn: parent
                                                    text: yCard.yaku.glyph
                                                    color: yCard.accent
                                                    font {
                                                        family: Theme.fontFamily
                                                        pixelSize: Math.round((Theme.fontSize + 4) * root.uiScale)
                                                        bold: true
                                                    }
                                                }
                                            }

                                            ColumnLayout {
                                                Layout.fillWidth: true
                                                spacing: Math.round(1 * root.uiScale)

                                                Text {
                                                    Layout.fillWidth: true
                                                    text: yCard.yaku.romaji + "  ·  " + yCard.yaku.english
                                                    color: Qt.lighter(Theme.fg, 1.15)
                                                    elide: Text.ElideRight
                                                    font {
                                                        family: Theme.fontFamily
                                                        pixelSize: Math.round((Theme.fontSize + 2) * root.uiScale)
                                                        bold: true
                                                    }
                                                }

                                                Text {
                                                    visible: yCard.yaku.jp !== ""
                                                    Layout.fillWidth: true
                                                    text: yCard.yaku.jp + (yCard.yaku.kana ? ("  " + yCard.yaku.kana) : "")
                                                    color: Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, 0.62)
                                                    elide: Text.ElideRight
                                                    font {
                                                        family: Theme.fontFamily
                                                        pixelSize: Math.round((Theme.fontSizeSmall + 1) * root.uiScale)
                                                    }
                                                }
                                            }

                                            Rectangle {
                                                implicitHeight: Math.round(24 * root.uiScale)
                                                implicitWidth: badgeLbl.implicitWidth + Math.round(12 * root.uiScale)
                                                radius: Math.round(5 * root.uiScale)
                                                color: Theme.bg
                                                border.width: 1
                                                border.color: Qt.rgba(yCard.accent.r, yCard.accent.g, yCard.accent.b, 0.45)

                                                Text {
                                                    id: badgeLbl
                                                    anchors.centerIn: parent
                                                    text: yCard.modelData.badge
                                                    color: yCard.accent
                                                    font {
                                                        family: Theme.fontFamily
                                                        pixelSize: Math.round((Theme.fontSizeSmall + 1) * root.uiScale)
                                                        bold: true
                                                    }
                                                }
                                            }
                                        }

                                        Flow {
                                            visible: yCard.modelData.tileGroups.length > 0
                                            Layout.fillWidth: true
                                            spacing: Math.round(8 * root.uiScale)

                                            Repeater {
                                                model: yCard.modelData.tileGroups

                                                Row {
                                                    id: grpRow
                                                    required property var modelData
                                                    spacing: Math.round(2 * root.uiScale)

                                                    Repeater {
                                                        model: grpRow.modelData

                                                        Rectangle {
                                                            id: miniTile
                                                            required property var modelData
                                                            readonly property color suitCol: root.tileSuitColor(modelData.suit)

                                                            implicitWidth: Math.max(Math.round(26 * root.uiScale), miniTileTxt.implicitWidth + Math.round(10 * root.uiScale))
                                                            implicitHeight: Math.round(28 * root.uiScale)
                                                            radius: Math.round(5 * root.uiScale)
                                                            color: Theme.bg
                                                            border.width: 1
                                                            border.color: Qt.rgba(suitCol.r, suitCol.g, suitCol.b, 0.55)

                                                            Text {
                                                                id: miniTileTxt
                                                                anchors.centerIn: parent
                                                                text: miniTile.modelData.label
                                                                color: miniTile.suitCol
                                                                font {
                                                                    family: Theme.fontFamily
                                                                    pixelSize: Math.round(Theme.fontSize * root.uiScale)
                                                                    bold: true
                                                                }
                                                            }
                                                        }
                                                    }
                                                }
                                            }
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: yCard.expanded ? yCard.yaku.details : yCard.yaku.summary
                                            color: yCard.expanded
                                                ? Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, 0.98)
                                                : Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, 0.90)
                                            wrapMode: Text.Wrap
                                            lineHeight: 1.22
                                            font {
                                                family: Theme.fontFamily
                                                pixelSize: Math.round((Theme.fontSize + 1) * root.uiScale)
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // --- Footer Hints ---
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 1
            color: Theme.muted
            opacity: 0.35
        }

        RowLayout {
            Layout.fillWidth: true

            Text {
                text: "j/k scroll  ·  0 all  ·  1-4 han  ·  o open  ·  c closed  ·  r rules  ·  p " + (root.isPoppedOut ? "dock" : "pop out")
                color: Theme.muted
                elide: Text.ElideRight
                Layout.fillWidth: true
                font {
                    family: Theme.fontFamily
                    pixelSize: Math.round(Theme.fontSize * root.uiScale)
                }
            }

            Text {
                text: "q / esc close"
                color: Theme.muted
                font {
                    family: Theme.fontFamily
                    pixelSize: Math.round(Theme.fontSize * root.uiScale)
                }
            }
        }
    }
}
