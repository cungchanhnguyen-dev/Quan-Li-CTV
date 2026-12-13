import QtQuick
import SStudio

// Thẻ thống kê: ô icon màu, nhãn nhỏ và số lớn. `highlighted`: thẻ nền xanh chuyển sắc, chữ trắng.
GlassPanel {
    id: root
    property string icon
    property int value: 0
    property string label
    property color accent: Theme.primary
    property bool highlighted: false

    implicitHeight: 85
    radius: 14

    Rectangle {
        visible: root.highlighted
        anchors.fill: parent
        radius: root.radius
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: Theme.primary }
            GradientStop { position: 1.0; color: Theme.primaryBright }
        }
    }
    Rectangle {
        id: tile
        x: 18
        width: 46
        height: 46
        radius: 13
        anchors.verticalCenter: parent.verticalCenter
        color: root.highlighted ? Qt.rgba(1, 1, 1, 0.2) : root.accent
        Icon {
            anchors.centerIn: parent
            name: root.icon
            size: 24
            color: Theme.textOnPrimary
        }
    }
    Column {
        x: 78
        anchors.verticalCenter: parent.verticalCenter
        spacing: -1
        Text {
            width: Math.min(implicitWidth, root.width - 88)
            text: root.label
            color: root.highlighted ? Theme.textOnPrimary : Theme.textSoft
            opacity: root.highlighted ? 0.9 : 1
            font.pixelSize: 14
            font.weight: Font.Medium
            elide: Text.ElideRight
        }
        Text {
            text: Theme.pad2(root.value)
            color: root.highlighted ? Theme.textOnPrimary : Theme.text
            font.pixelSize: 29
            font.weight: Font.Bold
        }
    }
}
