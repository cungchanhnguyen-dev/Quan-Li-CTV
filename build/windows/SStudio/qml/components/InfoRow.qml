import QtQuick
import SStudio

// Một dòng thông tin: icon + chữ (ngày, địa điểm, vị trí...).
Row {
    id: root
    property string icon
    property string text
    property real fontSize: 16.5
    property color color: Theme.textSoft
    property color iconColor: Theme.text
    property real maxTextWidth: 0
    spacing: fontSize * 0.85

    Icon {
        name: root.icon
        size: root.fontSize * 1.3
        color: root.iconColor
        anchors.verticalCenter: parent.verticalCenter
    }
    Text {
        text: root.text
        color: root.color
        font.pixelSize: root.fontSize
        width: root.maxTextWidth > 0 ? Math.min(implicitWidth, root.maxTextWidth) : implicitWidth
        elide: Text.ElideRight
        anchors.verticalCenter: parent.verticalCenter
    }
}
