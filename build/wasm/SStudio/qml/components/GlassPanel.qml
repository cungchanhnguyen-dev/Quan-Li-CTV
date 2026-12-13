import QtQuick
import SStudio

// Thẻ nền: mặt trắng bo góc, viền mảnh và bóng đổ nhẹ.
Item {
    id: root
    property real radius: 16
    property color fill: Theme.glassFill
    property color borderColor: Theme.glassBorder
    property real borderWidth: 1
    property bool shadow: true
    // Độ nổi: 1 cho thẻ trên trang, lớn hơn cho menu / hộp thoại nổi phía trên (bóng rộng và đậm hơn).
    property real elevation: 1
    default property alias content: holder.data

    // Bóng đổ mềm: vài lớp bo góc mờ dần lệch xuống dưới (nhẹ hơn nhiều so với hiệu ứng làm mờ).
    Repeater {
        model: root.shadow ? 4 : 0
        Rectangle {
            required property int index
            anchors.fill: parent
            anchors.leftMargin: -index * root.elevation
            anchors.rightMargin: -index * root.elevation
            anchors.topMargin: (1 - index) * root.elevation
            anchors.bottomMargin: (-2 - index * 2) * root.elevation
            radius: root.radius + index * root.elevation
            color: Theme.shadow
            opacity: (0.028 - index * 0.005) * (root.elevation > 1 ? 1.8 : 1)
        }
    }
    Rectangle {
        anchors.fill: parent
        radius: root.radius
        color: root.fill
        border.color: root.borderColor
        border.width: root.borderWidth
    }

    Item {
        id: holder
        anchors.fill: parent
    }
}
