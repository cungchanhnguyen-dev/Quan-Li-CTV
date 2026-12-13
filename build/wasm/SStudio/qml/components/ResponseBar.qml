import QtQuick
import SStudio

// Thanh phản hồi CTV: đồng ý / từ chối / chờ, kèm chú thích số lượng và tỉ lệ.
Item {
    id: root
    property int accepted: 0
    property int declined: 0
    property int pending: 0
    property bool showLegend: true
    property real barHeight: 19
    readonly property int total: accepted + declined + pending

    implicitHeight: barHeight + (showLegend ? 34 : 0)

    Rectangle {
        id: track
        width: parent.width
        height: root.barHeight
        radius: height / 2
        // Đoạn cuối (chờ phản hồi) chính là nền của thanh.
        color: root.total > 0 ? (root.pending > 0 ? Theme.amber : (root.declined > 0 ? Theme.red : Theme.green)) : Theme.divider

        Rectangle {
            visible: root.declined > 0 && root.pending > 0
            height: parent.height
            radius: height / 2
            width: root.total > 0 ? Math.max(height, parent.width * (root.accepted + root.declined) / root.total) : 0
            color: Theme.red
            Behavior on width { NumberAnimation { duration: 350; easing.type: Easing.OutCubic } }
        }
        Rectangle {
            visible: root.accepted > 0 && root.accepted < root.total
            height: parent.height
            radius: height / 2
            width: root.total > 0 ? Math.max(height, parent.width * root.accepted / root.total) : 0
            color: Theme.green
            Behavior on width { NumberAnimation { duration: 350; easing.type: Easing.OutCubic } }
        }
    }

    Text {
        visible: root.showLegend && root.total === 0
        anchors.top: track.bottom
        anchors.topMargin: 12
        text: "Chưa gửi lời mời nào cho giải này."
        color: Theme.textMuted
        font.pixelSize: 12
    }

    Item {
        visible: root.showLegend && root.total > 0
        anchors.top: track.bottom
        anchors.topMargin: 13
        width: parent.width
        height: 16

        component Legend: Row {
            property color swatch
            property string caption
            spacing: 8
            Rectangle { width: 12; height: 12; radius: 3; color: parent.swatch; anchors.verticalCenter: parent.verticalCenter }
            Text { text: parent.caption; color: Theme.textSoft; font.pixelSize: 12; anchors.verticalCenter: parent.verticalCenter }
        }
        Legend {
            anchors.left: parent.left
            swatch: Theme.green
            caption: "Đã đồng ý: " + Theme.pad2(root.accepted) + " (" + Theme.percent(root.accepted, root.total) + ")"
        }
        Legend {
            anchors.horizontalCenter: parent.horizontalCenter
            swatch: Theme.red
            caption: "Từ chối: " + Theme.pad2(root.declined) + " (" + Theme.percent(root.declined, root.total) + ")"
        }
        Legend {
            anchors.right: parent.right
            swatch: Theme.amber
            caption: "Chờ phản hồi: " + Theme.pad2(root.pending) + " (" + Theme.percent(root.pending, root.total) + ")"
        }
    }
}
