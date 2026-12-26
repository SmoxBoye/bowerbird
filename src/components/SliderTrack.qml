import QtQuick
import qs.config

Item {
    id: root

    property real ratio: 0.0
    property real uiScale: 1.0
    property color accentColor: Theme.accent
    property color trackColor: Theme.bg
    property color thumbColor: Theme.fg
    property color thumbBorderColor: accentColor
    property bool showThumb: true
    property bool fillVisible: true
    property int trackHeight: 8
    property int thumbSize: 14
    property bool wheelEnabled: false

    readonly property real clampedRatio: Math.max(0, Math.min(1, ratio))

    signal dragStarted()
    signal valueDragged(real newRatio)
    signal wheelStepped(int dir, bool fine)

    implicitHeight: Math.round(20 * uiScale)

    WheelHandler {
        enabled: root.wheelEnabled
        onWheel: event => {
            if (event.angleDelta.y === 0)
                return;
            const fine = (event.modifiers & Qt.ShiftModifier) !== 0;
            const dir = event.angleDelta.y > 0 ? 1 : -1;
            root.wheelStepped(dir, fine);
        }
    }

    Rectangle {
        id: track
        anchors {
            left: parent.left
            right: parent.right
            verticalCenter: parent.verticalCenter
        }
        height: Math.round(root.trackHeight * root.uiScale)
        radius: Math.round(4 * root.uiScale)
        color: root.trackColor

        Rectangle {
            anchors {
                left: parent.left
                top: parent.top
                bottom: parent.bottom
            }
            width: Math.round(parent.width * (root.fillVisible ? root.clampedRatio : 0))
            radius: parent.radius
            color: root.accentColor

            Behavior on width {
                enabled: !dragArea.pressed
                NumberAnimation {
                    duration: 75
                    easing.type: Easing.OutCubic
                }
            }

            Behavior on color {
                ColorAnimation { duration: Theme.animFast }
            }
        }
    }

    Rectangle {
        visible: root.showThumb
        anchors.verticalCenter: track.verticalCenter
        x: Math.max(0, Math.min(track.width - width,
            Math.round(track.width * root.clampedRatio - width / 2)))
        width: Math.round(root.thumbSize * root.uiScale)
        height: Math.round(root.thumbSize * root.uiScale)
        radius: width / 2
        color: root.thumbColor
        border.width: Math.max(1, Math.round(2 * root.uiScale))
        border.color: root.thumbBorderColor

        Behavior on x {
            enabled: !dragArea.pressed
            NumberAnimation {
                duration: 75
                easing.type: Easing.OutCubic
            }
        }
    }

    MouseArea {
        id: dragArea
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor

        function applyAt(mx) {
            if (track.width <= 0)
                return;
            root.valueDragged(Math.max(0, Math.min(1, mx / track.width)));
        }

        onPressed: mouse => {
            root.dragStarted();
            applyAt(mouse.x);
        }
        onPositionChanged: mouse => {
            if (pressed)
                applyAt(mouse.x);
        }
    }
}
