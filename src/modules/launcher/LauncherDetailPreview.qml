import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services

Rectangle {
    id: root

    property var selectedItem: null
    property real uiScale: 1.0

    readonly property bool isClipPreview: !!(selectedItem && selectedItem.kind === "clipboard" && selectedItem.preview)
    readonly property bool isLiveClipMatch: isClipPreview
        && selectedItem.clipEntry
        && !selectedItem.preview.isPrivate
        && Clipboard.previewId === selectedItem.clipEntry.id
    readonly property var preview: (selectedItem && selectedItem.preview)
        ? selectedItem.preview
        : null
    readonly property string resolvedBody: {
        if (!preview)
            return "";
        if (isLiveClipMatch && !selectedItem.clipEntry.isImage && Clipboard.previewText.length > 0)
            return Clipboard.previewText;
        return preview.body || "";
    }
    readonly property string resolvedImageSource: {
        if (!preview)
            return "";
        if (isLiveClipMatch && selectedItem.clipEntry.isImage)
            return Clipboard.previewImageSource;
        return preview.imageSource || "";
    }
    readonly property color accentColor: selectedItem && selectedItem.accentColor
        ? selectedItem.accentColor
        : Theme.accent

    Layout.fillWidth: true
    implicitHeight: prevCol.implicitHeight + Math.round(22 * uiScale)
    radius: Math.round(Theme.radius * uiScale)
    color: Theme.surface
    border.width: 1
    border.color: Qt.rgba(accentColor.r, accentColor.g, accentColor.b, 0.55)

    ColumnLayout {
        id: prevCol
        anchors {
            left: parent.left
            right: parent.right
            top: parent.top
            margins: Math.round(11 * root.uiScale)
        }
        spacing: Math.round(8 * root.uiScale)

        // Header: title, optional subtitle, optional badge pill
        RowLayout {
            Layout.fillWidth: true
            spacing: Math.round(8 * root.uiScale)

            ColumnLayout {
                Layout.fillWidth: true
                spacing: Math.round(2 * root.uiScale)

                Text {
                    Layout.fillWidth: true
                    text: root.preview ? root.preview.title : ""
                    textFormat: Text.PlainText
                    color: Qt.lighter(Theme.fg, 1.15)
                    elide: Text.ElideRight
                    font {
                        family: Theme.fontFamily
                        pixelSize: Math.round((Theme.fontSize + 2) * root.uiScale)
                        bold: true
                    }
                }

                Text {
                    visible: !!root.preview && root.preview.subtitle !== ""
                    Layout.fillWidth: true
                    text: root.preview ? root.preview.subtitle : ""
                    textFormat: Text.PlainText
                    color: Theme.muted
                    elide: Text.ElideRight
                    font {
                        family: Theme.fontFamily
                        pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                    }
                }
            }

            Rectangle {
                visible: !!root.preview && root.preview.badge !== ""
                implicitHeight: Math.round(24 * root.uiScale)
                implicitWidth: prevBadgeTxt.implicitWidth + Math.round(14 * root.uiScale)
                radius: Math.round(6 * root.uiScale)
                color: Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.2)
                border.width: 1
                border.color: root.accentColor

                Text {
                    id: prevBadgeTxt
                    anchors.centerIn: parent
                    text: root.preview ? root.preview.badge : ""
                    textFormat: Text.PlainText
                    color: root.accentColor
                    font {
                        family: Theme.fontFamily
                        pixelSize: Math.round(Theme.fontSizeSmall * root.uiScale)
                        bold: true
                    }
                }
            }
        }

        // Optional metadata tag chips
        Flow {
            visible: !!root.preview && root.preview.tags && root.preview.tags.length > 0
            Layout.fillWidth: true
            spacing: Math.round(6 * root.uiScale)

            Repeater {
                model: (root.preview && root.preview.tags) ? root.preview.tags : []

                Rectangle {
                    id: tagChip
                    required property string modelData
                    implicitHeight: Math.round(22 * root.uiScale)
                    implicitWidth: tagLbl.implicitWidth + Math.round(12 * root.uiScale)
                    radius: Math.round(5 * root.uiScale)
                    color: Theme.bg
                    border.width: 1
                    border.color: Qt.rgba(Theme.muted.r, Theme.muted.g, Theme.muted.b, 0.55)

                    Text {
                        id: tagLbl
                        anchors.centerIn: parent
                        text: tagChip.modelData
                        textFormat: Text.PlainText
                        color: Theme.blue
                        font {
                            family: Theme.fontFamily
                            pixelSize: Math.round(Math.max(10, Theme.fontSizeSmall - 1) * root.uiScale)
                            bold: true
                        }
                    }
                }
            }
        }

        // Optional image thumbnail preview (e.g. clipboard image history)
        Rectangle {
            visible: root.resolvedImageSource.length > 0
            Layout.fillWidth: true
            implicitHeight: Math.round(140 * root.uiScale)
            radius: Math.round(Theme.radius * root.uiScale)
            color: Theme.bg
            clip: true

            Image {
                anchors.fill: parent
                anchors.margins: Math.round(6 * root.uiScale)
                source: root.resolvedImageSource
                fillMode: Image.PreserveAspectFit
                asynchronous: true
            }
        }

        // Detail body text
        Text {
            visible: root.resolvedBody.length > 0
            Layout.fillWidth: true
            text: root.resolvedBody
            textFormat: Text.PlainText
            color: Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, 0.92)
            wrapMode: Text.Wrap
            maximumLineCount: 10
            elide: Text.ElideRight
            lineHeight: 1.22
            font {
                family: Theme.fontFamily
                pixelSize: Math.round(Theme.fontSize * root.uiScale)
            }
        }
    }
}
