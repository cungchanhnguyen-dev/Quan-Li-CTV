import QtQuick
import QtQuick.Controls.Basic
import SStudio

// Trang "Tổng quan": số liệu chung, các giải sắp diễn ra và hoạt động gần đây.
Item {
    id: page
    property var shell
    readonly property string title: "Tổng quan"
    readonly property string subtitle: "Xin chào " + (Backend.profile.full_name || "") + " - tình hình nhân sự các giải sắp diễn ra."
    readonly property string actionText: "Tạo lịch giải"
    function triggerAction() { shell.openEventForm("") }

    Row {
        id: stats
        width: parent.width
        spacing: 19
        readonly property real cardWidth: (width - spacing * 3) / 4
        StatCard { width: stats.cardWidth; icon: "users"; value: Backend.statCtv; label: "CTV hoạt động"; highlighted: true }
        StatCard { width: stats.cardWidth; icon: "calendar"; value: Backend.statEvents; label: "Giải sắp diễn ra"; accent: Theme.blue }
        StatCard { width: stats.cardWidth; icon: "circle-check"; value: Backend.statAccepted; label: "Đã xác nhận"; accent: Theme.green }
        StatCard { width: stats.cardWidth; icon: "clock"; value: Backend.statPending; label: "Chờ phản hồi"; accent: Theme.amber }
    }

    GlassPanel {
        id: upcoming
        x: -4
        y: 107
        width: (parent.width + 9) * 0.6 - 9
        height: parent.height - y
        radius: 20

        Text { x: 20; y: 16; text: "Giải sắp diễn ra"; color: Theme.text; font.pixelSize: 21; font.weight: Font.DemiBold }

        ListView {
            id: list
            x: 16
            y: 58
            width: parent.width - 28
            height: parent.height - 70
            clip: true
            spacing: 10
            model: Backend.events
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: ScrollBar { width: 6; contentItem: Rectangle { radius: 3; color: Theme.scrollbar } }

            delegate: Rectangle {
                id: entry
                required property var model
                readonly property bool upcomingEvent: !model.cancelled && !model.isPast
                width: list.width - 8
                height: upcomingEvent ? 96 : 0
                visible: upcomingEvent
                radius: 14
                color: Theme.glassFillLight
                border.color: Theme.glassBorder

                Text {
                    x: 16
                    y: 12
                    width: parent.width - 150
                    text: entry.model.name
                    color: Theme.text
                    font.pixelSize: 17
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                }
                Text {
                    x: 16
                    y: 38
                    width: parent.width - 32
                    text: entry.model.dateText + " · " + entry.model.timeText + " · " + entry.model.venue
                    color: Theme.textSoft
                    font.pixelSize: 13
                    elide: Text.ElideRight
                }
                Text {
                    anchors.right: parent.right
                    anchors.rightMargin: 16
                    y: 14
                    text: entry.model.accepted + "/" + entry.model.needed + " đã đồng ý"
                    color: entry.model.accepted >= entry.model.needed ? Theme.greenText : Theme.amberText
                    font.pixelSize: 13
                    font.weight: Font.Medium
                }
                ResponseBar {
                    x: 16
                    y: 66
                    width: parent.width - 32
                    barHeight: 12
                    showLegend: false
                    accepted: entry.model.accepted
                    declined: entry.model.declined
                    pending: entry.model.pending
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: page.shell.openEventDetail(entry.model.id)
                }
            }
        }
        StateView {
            anchors.fill: list
            visible: Backend.statEvents === 0
            kind: "empty"
            icon: "calendar"
            title: "Chưa có giải sắp diễn ra"
            actionText: "Tạo lịch giải"
            onAction: page.shell.openEventForm("")
        }
    }

    GlassPanel {
        anchors.left: upcoming.right
        anchors.leftMargin: 18
        anchors.right: parent.right
        anchors.rightMargin: -5
        y: 107
        height: parent.height - y
        radius: 20

        Text { x: 20; y: 16; text: "Hoạt động gần đây"; color: Theme.text; font.pixelSize: 21; font.weight: Font.DemiBold }
        NotificationList {
            x: 14
            y: 58
            width: parent.width - 22
            height: parent.height - 70
            onItemClicked: notification => {
                if (notification.eventId !== "")
                    page.shell.openEventDetail(notification.eventId)
            }
        }
    }
}
