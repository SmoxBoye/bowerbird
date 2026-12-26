import QtQuick
import qs.config

Rectangle {
    id: root

    default property alias content: contentContainer.data

    property real uiScale: 1.0
    property color backgroundColor: Theme.bg
    property color hoverColor: Theme.surface
    property color highlightColor: Theme.accent
    property bool highlighted: false
    property bool interactive: false
    property bool clickable: interactive
    property bool rightClickable: false
    property bool middleClickable: false
    property bool scrollable: false
    property int horizontalPadding: Math.round(Theme.pillPadding * uiScale)
    property real minWidth: 0
    readonly property bool hovered: hoverHandler.hovered

    signal clicked()
    signal rightClicked()
    signal middleClicked()
    signal wheeled(int deltaY)

    radius: Math.round(Theme.radius * uiScale)
    implicitHeight: Math.round(Theme.pillHeight * uiScale)
    implicitWidth: Math.max(
        Math.round(minWidth * uiScale),
        (contentContainer.children.length === 1
            ? Math.max(contentContainer.children[0].implicitWidth, contentContainer.children[0].width)
            : contentContainer.childrenRect.width) + horizontalPadding * 2
    )

    color: highlighted
        ? highlightColor
        : (interactive && hovered ? hoverColor : backgroundColor)

    Behavior on color {
        ColorAnimation {
            duration: Theme.animNormal
        }
    }

    HoverHandler {
        id: hoverHandler
        cursorShape: root.interactive ? Qt.PointingHandCursor : Qt.ArrowCursor
    }

    TapHandler {
        enabled: root.clickable
        acceptedButtons: Qt.LeftButton
        onTapped: root.clicked()
    }

    TapHandler {
        enabled: root.rightClickable
        acceptedButtons: Qt.RightButton
        onTapped: root.rightClicked()
    }

    TapHandler {
        enabled: root.middleClickable
        acceptedButtons: Qt.MiddleButton
        onTapped: root.middleClicked()
    }

    WheelHandler {
        enabled: root.scrollable
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: event => {
            if (event.angleDelta.y !== 0)
                root.wheeled(event.angleDelta.y);
        }
    }

    Item {
        id: contentContainer
        anchors.centerIn: parent
        implicitWidth: children.length === 1 ? children[0].implicitWidth : childrenRect.width
        implicitHeight: children.length === 1 ? children[0].implicitHeight : childrenRect.height
        width: implicitWidth
        height: implicitHeight
    }
}
