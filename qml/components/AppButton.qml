import QtQuick
import SStudio

// Nút bấm: kiểu "primary" (xanh dương đặc), "outline" (nền trắng viền mảnh) hoặc "danger".
Item {
    id: root
    property string text
    property string icon
    property string kind: "primary"
    property bool busy: false
    property real fontSize: 16
    property real iconSize: fontSize * 1.25
    property real horizontalPadding: 18
    signal clicked()

    implicitHeight: 42
    implicitWidth: row.implicitWidth + horizontalPadding * 2
    opacity: enabled ? 1 : 0.45
    activeFocusOnTab: true
    Keys.onReturnPressed: if (!busy) clicked()
    Keys.onSpacePressed: if (!busy) clicked()

    readonly property color tone: kind === "primary" ? Theme.textOnPrimary : (kind === "danger" ? Theme.redText : Theme.text)

    Rectangle {
        anchors.fill: parent
        radius: 10
        visible: root.kind === "primary"
        color: area.pressed ? Theme.primaryDeep : (area.containsMouse ? Theme.primaryBright : Theme.primary)
    }
    Rectangle {
        anchors.fill: parent
        radius: 10
        visible: root.kind !== "primary"
        color: area.pressed ? Theme.chipFill : (area.containsMouse ? Theme.hoverFill : Theme.fieldFill)
        border.color: root.kind === "danger" ? "#f3b4ba" : (root.activeFocus ? Theme.primary : Theme.fieldBorder)
        border.width: 1
    }
    Rectangle {
        anchors.fill: parent
        anchors.margins: -3
        radius: 13
        color: "transparent"
        border.color: Theme.primaryBright
        border.width: 1.5
        opacity: 0.6
        visible: root.activeFocus && root.kind === "primary"
    }

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 8
        Icon {
            visible: root.icon !== "" && !root.busy
            name: root.icon
            size: root.iconSize
            color: root.tone
            strokeWidth: 2.4
            anchors.verticalCenter: parent.verticalCenter
        }
        Icon {
            visible: root.busy
            name: "refresh-cw"
            size: root.iconSize
            color: root.tone
            anchors.verticalCenter: parent.verticalCenter
            RotationAnimator on rotation { from: 0; to: 360; duration: 900; loops: Animation.Infinite; running: root.busy }
        }
        Text {
            text: root.text
            visible: text !== ""
            color: root.tone
            font.pixelSize: root.fontSize
            font.weight: Font.DemiBold
            anchors.verticalCenter: parent.verticalCenter
        }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        enabled: !root.busy
        onClicked: root.clicked()
    }
}
