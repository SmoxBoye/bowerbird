import QtQuick
import QtQuick.Layouts
import qs.config

Rectangle {
    id: root

    property var selectedItem: null
    property real uiScale: 1.0

    readonly property var yaku: (selectedItem && selectedItem.kind === "yaku") ? selectedItem.yakuItem : null
    readonly property var groups: (selectedItem && selectedItem.kind === "yaku" && selectedItem.tileGroups) ? selectedItem.tileGroups : []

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

    Layout.fillWidth: true
    implicitHeight: prevCol.implicitHeight + Math.round(22 * uiScale)
    radius: Math.round(Theme.radius * uiScale)
    color: Theme.surface
    border.width: 1
    border.color: selectedItem ? Qt.rgba(selectedItem.accentColor.r, selectedItem.accentColor.g, selectedItem.accentColor.b, 0.55) : Theme.muted

    ColumnLayout {
        id: prevCol
        anchors {
            left: parent.left
            right: parent.right
            top: parent.top
            margins: Math.round(11 * root.uiScale)
        }
        spacing: Math.round(8 * root.uiScale)

        // Header: Title + Japanese kana/kanji + Han badge
        RowLayout {
            Layout.fillWidth: true
            spacing: Math.round(8 * root.uiScale)

            ColumnLayout {
                Layout.fillWidth: true
                spacing: Math.round(2 * root.uiScale)

                Text {
                    Layout.fillWidth: true
                    text: root.yaku
                        ? (root.yaku.category === "score"
                            ? root.yaku.romaji
                            : (root.yaku.romaji + "  ·  " + root.yaku.english))
                        : ""
                    color: Qt.lighter(Theme.fg, 1.15)
                    elide: Text.ElideRight
                    font {
                        family: Theme.fontFamily
                        pixelSize: Math.round((Theme.fontSize + 2) * root.uiScale)
                        bold: true
                    }
                }

                Text {
                    visible: !!root.yaku && root.yaku.jp !== ""
                    Layout.fillWidth: true
                    text: root.yaku
                        ? (root.yaku.jp + (root.yaku.kana ? ("  ·  " + root.yaku.kana) : ""))
                        : ""
                    color: Theme.muted
                    elide: Text.ElideRight
                    font {
                        family: Theme.fontFamily
                        pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                    }
                }
            }

            Rectangle {
                visible: !!root.selectedItem && !!root.selectedItem.badge
                implicitHeight: Math.round(24 * root.uiScale)
                implicitWidth: prevBadgeTxt.implicitWidth + Math.round(14 * root.uiScale)
                radius: Math.round(6 * root.uiScale)
                color: root.selectedItem
                    ? Qt.rgba(root.selectedItem.accentColor.r, root.selectedItem.accentColor.g, root.selectedItem.accentColor.b, 0.2)
                    : Theme.bg
                border.width: 1
                border.color: root.selectedItem ? root.selectedItem.accentColor : Theme.muted

                Text {
                    id: prevBadgeTxt
                    anchors.centerIn: parent
                    text: root.selectedItem ? (root.selectedItem.badge || "") : ""
                    color: root.selectedItem ? root.selectedItem.accentColor : Theme.fg
                    font {
                        family: Theme.fontFamily
                        pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                        bold: true
                    }
                }
            }
        }

        // Styled mini Mahjong tile chips grouped by meld
        Flow {
            visible: root.groups.length > 0
            Layout.fillWidth: true
            spacing: Math.round(10 * root.uiScale)

            Repeater {
                model: root.groups

                Row {
                    id: meldRow
                    required property var modelData
                    spacing: Math.round(2 * root.uiScale)

                    Repeater {
                        model: meldRow.modelData

                        Rectangle {
                            id: tileChip
                            required property var modelData
                            readonly property color suitCol: root.tileSuitColor(modelData.suit)

                            implicitWidth: Math.max(Math.round(26 * root.uiScale), tileLbl.implicitWidth + Math.round(10 * root.uiScale))
                            implicitHeight: Math.round(30 * root.uiScale)
                            radius: Math.round(5 * root.uiScale)
                            color: Theme.bg
                            border.width: 1
                            border.color: Qt.rgba(suitCol.r, suitCol.g, suitCol.b, 0.55)

                            // Subtle bottom tile-back ridge for crisp mahjong tile feel
                            Rectangle {
                                anchors {
                                    left: parent.left
                                    right: parent.right
                                    bottom: parent.bottom
                                    leftMargin: 2
                                    rightMargin: 2
                                    bottomMargin: 1
                                }
                                height: Math.max(2, Math.round(2 * root.uiScale))
                                radius: 1
                                color: tileChip.suitCol
                                opacity: 0.7
                            }

                            Text {
                                id: tileLbl
                                anchors {
                                    horizontalCenter: parent.horizontalCenter
                                    verticalCenter: parent.verticalCenter
                                    verticalCenterOffset: -Math.round(1 * root.uiScale)
                                }
                                text: tileChip.modelData.label
                                color: tileChip.suitCol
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

        // Full rules, edge-case notes, or Ron/Tsumo payout breakdown
        Text {
            Layout.fillWidth: true
            text: root.yaku ? root.yaku.details : ""
            color: Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, 0.92)
            wrapMode: Text.Wrap
            lineHeight: 1.22
            font {
                family: Theme.fontFamily
                pixelSize: Math.round(Theme.fontSize * root.uiScale)
            }
        }
    }
}
