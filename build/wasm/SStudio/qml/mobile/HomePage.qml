import QtQuick
import SStudio

// Trang chủ app CTV: lời chào và các lời mời đang chờ phản hồi.
Item {
    id: page
    property var shell
    readonly property int pendingCount: Backend.pendingInvitations.count
    readonly property string firstName: {
        const parts = (Backend.profile.full_name || "").trim().split(/\s+/)
        return parts.length >= 2 ? parts.slice(-2).join(" ") : parts.join(" ")
    }

    ListView {
        id: list
        // Lề ngang đặt ở ListView vì ListView tự đặt x của delegate về 0.
        anchors.fill: parent
        anchors.leftMargin: 11
        anchors.rightMargin: 11
        clip: true
        spacing: 14
        model: Backend.pendingInvitations
        bottomMargin: 16

        header: Item {
            width: list.width
            height: 106

            Avatar {
                x: 4
                y: 25
                size: 58
                name: Backend.profile.full_name || ""
                source: Backend.profile.avatar_url || ""
            }
            Text {
                id: greeting
                x: 79
                y: 26
                width: Math.min(implicitWidth, parent.width - 78 - 30)
                text: "Chào " + page.firstName
                color: Theme.text
                font.pixelSize: 21
                font.weight: Font.DemiBold
                elide: Text.ElideRight
            }
            // Bàn tay vẫy là ảnh (Noto Emoji) vì trình duyệt và một số máy không có phông emoji.
            Image {
                anchors.left: greeting.right
                anchors.leftMargin: 7
                anchors.verticalCenter: greeting.verticalCenter
                width: 23
                height: 23
                source: "../../assets/images/wave.png"
                mipmap: true
            }
            Text {
                x: 79
                y: 57
                width: parent.width - 78
                text: page.pendingCount > 0 ? "Bạn có " + page.pendingCount + " lời mời tham gia sự kiện mới."
                                            : "Hiện chưa có lời mời mới."
                color: Theme.textSoft
                font.pixelSize: 13
                elide: Text.ElideRight
            }
        }

        delegate: InvitationCard {
            id: card
            required property var model
            width: list.width
            busy: Backend.busy
            invitation: ({
                id: model.id, eventName: model.eventName, coverUrl: model.coverUrl, dateText: model.dateText,
                timeText: model.timeText, venue: model.venue, position: model.position, conflictText: model.conflictText
            })
            onAccepted: page.shell.accept(card.invitation)
            onDeclined: page.shell.askDecline(card.invitation)
            onOpened: page.shell.openInvitation(card.invitation.id)
        }
    }

    StateView {
        anchors.fill: parent
        anchors.topMargin: 106
        visible: page.pendingCount === 0
        kind: "empty"
        icon: "inbox"
        title: "Không có lời mời đang chờ"
        message: "Khi quản lý gửi lời mời cộng tác, bạn sẽ thấy ở đây và nhận thông báo."
    }
}
