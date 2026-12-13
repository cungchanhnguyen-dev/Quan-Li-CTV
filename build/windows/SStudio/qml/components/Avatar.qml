import QtQuick
import QtQuick.Effects
import SStudio

// Ảnh đại diện tròn có viền xanh nhạt. Không có ảnh thì hiện chữ cái đầu của tên.
Item {
    id: root
    property string name
    property string source
    property real size: 42

    implicitWidth: size
    implicitHeight: size

    readonly property string initials: {
        const parts = name.trim().split(/\s+/).filter(p => p.length > 0)
        if (parts.length === 0) return "?"
        const last = parts[parts.length - 1]
        return (parts.length > 1 ? parts[parts.length - 2].charAt(0) : "") + last.charAt(0)
    }

    Rectangle {
        anchors.fill: parent
        radius: width / 2
        color: "#c9d9ff"
    }
    Rectangle {
        id: inner
        anchors.fill: parent
        anchors.margins: Math.max(1.5, root.size * 0.045)
        radius: width / 2
        color: Theme.chipFill

        Text {
            visible: photo.status !== Image.Ready
            anchors.centerIn: parent
            text: root.initials.toUpperCase()
            color: Theme.primary
            font.family: Theme.fontFamily
            font.pixelSize: root.size * 0.36
            font.weight: Font.DemiBold
        }
    }

    Image {
        id: photo
        anchors.fill: inner
        source: root.source
        visible: false
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        sourceSize: Qt.size(160, 160)
    }
    Rectangle {
        id: mask
        anchors.fill: inner
        radius: width / 2
        visible: false
        layer.enabled: true
    }
    MultiEffect {
        visible: photo.status === Image.Ready
        anchors.fill: inner
        source: photo
        maskEnabled: true
        maskSource: mask
    }
}
