import QtQuick
import QtQuick.Effects
import SStudio

// Ảnh bìa giải đấu bo góc. Giải chưa có cover_url thì dùng ảnh sân khấu mặc định đi kèm app.
Item {
    id: root
    property string source
    property real radius: 14
    // Ảnh từ mạng tải lỗi thì hiện ảnh mặc định cho tới khi `source` đổi sang ảnh khác.
    property bool failed: false
    onSourceChanged: failed = false

    Image {
        id: image
        anchors.fill: parent
        source: root.source !== "" && !root.failed ? root.source : Qt.resolvedUrl("../../assets/images/default-cover.png")
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        visible: false
        onStatusChanged: if (status === Image.Error) root.failed = true
    }
    Rectangle {
        id: mask
        anchors.fill: parent
        radius: root.radius
        visible: false
        layer.enabled: true
    }
    MultiEffect {
        anchors.fill: parent
        source: image
        maskEnabled: true
        maskSource: mask
    }
    Rectangle {
        anchors.fill: parent
        radius: root.radius
        color: "transparent"
        border.color: Theme.glassBorderBright
        border.width: 1
    }
}
