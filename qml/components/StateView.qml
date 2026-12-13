import QtQuick
import SStudio

// Trạng thái thay cho nội dung: đang tải, lỗi mạng, danh sách trống.
Item {
    id: root
    property string kind: "empty"     // "loading" | "error" | "empty"
    property string title
    property string message
    property string actionText
    property string icon: kind === "error" ? "wifi-off" : (kind === "loading" ? "refresh-cw" : "inbox")
    property bool compact: false
    signal action()

    Column {
        anchors.centerIn: parent
        width: Math.min(parent.width - 32, 360)
        spacing: root.compact ? 6 : 10

        Icon {
            anchors.horizontalCenter: parent.horizontalCenter
            name: root.icon
            size: root.compact ? 26 : 38
            color: root.kind === "error" ? Theme.amber : Theme.primary
            RotationAnimator on rotation {
                from: 0; to: 360; duration: 1000; loops: Animation.Infinite
                running: root.kind === "loading" && root.visible
            }
        }
        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            text: root.title !== "" ? root.title : (root.kind === "loading" ? "Đang tải dữ liệu..." : "")
            visible: text !== ""
            color: Theme.text
            font.pixelSize: root.compact ? 15 : 17
            font.weight: Font.Medium
        }
        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            text: root.message
            visible: text !== ""
            color: Theme.textMuted
            font.pixelSize: 13
        }
        AppButton {
            visible: root.actionText !== ""
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.actionText
            kind: "outline"
            implicitHeight: 36
            fontSize: 14
            onClicked: root.action()
        }
    }
}
