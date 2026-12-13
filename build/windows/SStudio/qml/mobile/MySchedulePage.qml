import QtQuick
import SStudio

// "Lịch giải" của CTV: các giải đã đồng ý tham gia, sắp theo thời gian.
Item {
    id: page
    property var shell

    Text {
        id: heading
        x: 15
        y: 6
        text: "Lịch giải của tôi"
        color: Theme.text
        font.pixelSize: 22
        font.weight: Font.DemiBold
    }

    ListView {
        id: list
        anchors.top: heading.bottom
        anchors.topMargin: 14
        anchors.bottom: parent.bottom
        // Lề ngang đặt ở ListView vì ListView tự đặt x của delegate về 0.
        x: 11
        width: parent.width - 22
        clip: true
        spacing: 10
        bottomMargin: 16
        model: Backend.scheduleInvitations

        delegate: GlassPanel {
            id: entry
            required property var model
            width: list.width
            height: 104
            radius: 14

            Rectangle {
                x: 12
                y: 12
                width: 58
                height: 80
                radius: 12
                color: Theme.chipFill
                Column {
                    anchors.centerIn: parent
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: entry.model.startDate.substring(0, 2)
                        color: Theme.text
                        font.pixelSize: 24
                        font.weight: Font.Bold
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "Th" + parseInt(entry.model.startDate.substring(3, 5))
                        color: Theme.primary
                        font.pixelSize: 12
                    }
                }
            }
            Column {
                x: 84
                y: 12
                width: parent.width - 96
                spacing: 5
                Text {
                    width: parent.width
                    text: entry.model.eventName
                    color: Theme.text
                    font.pixelSize: 16
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                }
                InfoRow { icon: "clock"; text: entry.model.timeText; fontSize: 13; maxTextWidth: parent.width - 30 }
                InfoRow { icon: "map-pin"; text: entry.model.venue; fontSize: 13; maxTextWidth: parent.width - 30 }
                InfoRow { icon: "briefcase"; text: entry.model.position; fontSize: 13; maxTextWidth: parent.width - 30 }
            }
            MouseArea { anchors.fill: parent; onClicked: page.shell.openInvitation(entry.model.id) }
        }
    }

    StateView {
        anchors.fill: list
        visible: list.count === 0
        kind: "empty"
        icon: "calendar"
        title: "Chưa có lịch giải"
        message: "Các giải bạn đã đồng ý tham gia sẽ xuất hiện ở đây."
    }
}
