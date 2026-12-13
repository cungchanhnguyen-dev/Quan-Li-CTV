import QtQuick
import QtQuick.Controls.Basic
import SStudio

// Trang "Sự kiện": quản lý giải đấu - tạo, sửa, hủy, mời CTV và xem lời mời.
Item {
    id: page
    property var shell
    readonly property string title: "Sự kiện"
    readonly property string subtitle: "Tạo giải, chọn cộng tác viên và theo dõi phản hồi theo từng giải."
    readonly property string actionText: "Tạo lịch giải"
    function triggerAction() { shell.openEventForm("") }

    ListView {
        id: list
        x: -4
        width: parent.width + 9
        height: parent.height
        clip: true
        spacing: 14
        model: Backend.events
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: ScrollBar { width: 6; contentItem: Rectangle { radius: 3; color: Theme.scrollbar } }

        delegate: GlassPanel {
            id: card
            required property var model
            readonly property bool openEvent: !model.cancelled && !model.isPast
            width: list.width - 10
            height: 148
            radius: 18
            opacity: openEvent ? 1 : 0.7

            EventCover { x: 16; y: 16; width: 188; height: 116; radius: 12; source: card.model.coverUrl }

            Text {
                x: 222
                y: 14
                width: parent.width - 222 - 190
                text: card.model.name
                color: Theme.text
                font.pixelSize: 21
                font.weight: Font.DemiBold
                elide: Text.ElideRight
            }
            StatusBadge {
                anchors.right: parent.right
                anchors.rightMargin: 16
                y: 14
                fontSize: 12
                statusKey: card.model.cancelled ? "cancelled" : (card.model.isPast ? "past" : "scheduled")
            }
            Row {
                x: 222
                y: 48
                spacing: 18
                InfoRow { icon: "calendar"; text: card.model.dateText + " · " + card.model.timeText; fontSize: 14 }
                InfoRow { icon: "map-pin"; text: card.model.venue; fontSize: 14; maxTextWidth: 260 }
                InfoRow { icon: "timer"; text: "Hạn: " + card.model.deadlineText; fontSize: 14 }
            }
            Text {
                x: 222
                y: 76
                width: parent.width - 222 - 20
                text: "Cần: " + card.model.positionsText + "   ·   Đã đồng ý " + card.model.accepted + "/" + card.model.needed
                      + ", chờ " + card.model.pending + ", từ chối " + card.model.declined
                color: Theme.textMuted
                font.pixelSize: 13
                elide: Text.ElideRight
            }
            ResponseBar {
                x: 222
                y: 108
                width: parent.width - 222 - 420
                barHeight: 12
                showLegend: false
                accepted: card.model.accepted
                declined: card.model.declined
                pending: card.model.pending
            }
            Row {
                anchors.right: parent.right
                anchors.rightMargin: 16
                y: 98
                spacing: 8
                AppButton {
                    implicitHeight: 34; fontSize: 13; horizontalPadding: 12
                    kind: "outline"; icon: "list-checks"; text: "Lời mời"
                    onClicked: page.shell.openEventDetail(card.model.id)
                }
                AppButton {
                    visible: !card.model.cancelled
                    implicitHeight: 34; fontSize: 13; horizontalPadding: 12
                    kind: "outline"; icon: "pencil"; text: "Sửa"
                    onClicked: page.shell.openEventForm(card.model.id)
                }
                AppButton {
                    visible: card.openEvent
                    implicitHeight: 34; fontSize: 13; horizontalPadding: 12
                    kind: "danger"; icon: "calendar-x"; text: "Hủy"
                    onClicked: page.shell.confirm("Hủy giải đấu",
                        "Hủy giải \"" + card.model.name + "\"? Các CTV đã được mời sẽ nhận thông báo. Thao tác này không hoàn tác được.",
                        "Hủy giải", () => Backend.cancelEvent(card.model.id))
                }
                AppButton {
                    visible: card.openEvent
                    implicitHeight: 34; fontSize: 13; horizontalPadding: 12
                    icon: "send"; text: "Mời CTV"
                    onClicked: page.shell.openInvite(card.model.id, "")
                }
            }
        }
    }

    StateView {
        anchors.fill: parent
        visible: list.count === 0
        kind: "empty"
        icon: "layers"
        title: "Chưa có giải đấu nào"
        message: "Tạo giải đấu, nhập vị trí công việc cần CTV rồi gửi lời mời."
        actionText: "Tạo lịch giải"
        onAction: page.shell.openEventForm("")
    }
}
