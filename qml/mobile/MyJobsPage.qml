import QtQuick
import SStudio

// "Công việc" của CTV: toàn bộ lời mời đã nhận kèm trạng thái phản hồi.
Item {
    id: page
    property var shell

    Text {
        id: heading
        x: 15
        y: 6
        text: "Công việc được mời"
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
        model: Backend.myInvitations

        delegate: GlassPanel {
            id: entry
            required property var model
            width: list.width
            height: 98
            radius: 14
            opacity: entry.model.statusKey === "cancelled" || entry.model.isPast ? 0.65 : 1

            Icon {
                x: 14
                y: 15
                name: Theme.roleIcon(entry.model.position)
                size: 22
                color: Theme.primary
            }
            Column {
                x: 48
                y: 12
                width: parent.width - 60
                spacing: 3
                Text {
                    width: parent.width
                    text: entry.model.position
                    color: Theme.text
                    font.pixelSize: 16
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                }
                Text {
                    width: parent.width
                    text: entry.model.eventName
                    color: Theme.textSoft
                    font.pixelSize: 13
                    elide: Text.ElideRight
                }
                Text {
                    width: parent.width
                    text: entry.model.dateText + " · " + entry.model.timeText
                    color: Theme.textMuted
                    font.pixelSize: 12
                }
            }
            StatusBadge {
                x: 48
                y: 66
                fontSize: 11
                statusKey: entry.model.statusKey
            }
            MouseArea { anchors.fill: parent; onClicked: page.shell.openInvitation(entry.model.id) }
        }
    }

    StateView {
        anchors.fill: list
        visible: list.count === 0
        kind: "empty"
        icon: "clipboard-check"
        title: "Chưa có công việc nào"
        message: "Lịch sử lời mời và phản hồi của bạn sẽ hiển thị ở đây."
    }
}
