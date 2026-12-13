import QtQuick
import SStudio

// Nút vuông chỉ có icon (chuông, lọc, ba chấm...). `framed: false` để bỏ khung.
// `badge` hiện chấm đỏ; `badgeText` khác rỗng thì hiện số trong chấm.
Item {
    id: root
    property string icon
    property real size: 40
    property real iconSize: size * 0.5
    property bool framed: true
    property bool badge: false
    property string badgeText
    property bool active: false
    property bool spinning: false
    property color iconColor: Theme.textSoft
    signal clicked()

    implicitWidth: size
    implicitHeight: size
    opacity: enabled ? 1 : 0.4
    onSpinningChanged: if (!spinning) glyph.rotation = 0

    Rectangle {
        anchors.fill: parent
        radius: 10
        visible: root.framed || area.containsMouse
        color: area.pressed || root.active ? Theme.chipFill : (area.containsMouse ? Theme.hoverFill : Theme.fieldFill)
        border.color: root.active ? Theme.primary : Theme.glassBorder
        border.width: root.framed ? 1 : 0
    }
    Icon {
        id: glyph
        anchors.centerIn: parent
        name: root.icon
        size: root.iconSize
        color: root.active ? Theme.primary : root.iconColor
        RotationAnimator on rotation { from: 0; to: 360; duration: 900; loops: Animation.Infinite; running: root.spinning }
    }
    Rectangle {
        visible: root.badge
        height: root.badgeText !== "" ? 16 : root.size * 0.22
        width: root.badgeText !== "" ? Math.max(16, badgeLabel.implicitWidth + 8) : height
        radius: height / 2
        color: Theme.red
        border.color: Theme.fieldFill
        border.width: 1.5
        x: parent.width - width * 0.7
        y: -height * 0.3
        Text {
            id: badgeLabel
            anchors.centerIn: parent
            visible: root.badgeText !== ""
            text: root.badgeText
            color: Theme.textOnPrimary
            font.pixelSize: 10
            font.weight: Font.Bold
        }
    }
    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
