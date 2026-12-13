import QtQuick
import QtQuick.Controls.Basic
import SStudio

// Danh sách thông báo của tài khoản đang đăng nhập (dùng cho cả desktop và mobile).
Item {
    id: root
    signal itemClicked(var notification)

    ListView {
        id: list
        anchors.fill: parent
        clip: true
        spacing: 6
        model: Backend.notifications
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: ScrollBar {
            policy: list.contentHeight > list.height ? ScrollBar.AlwaysOn : ScrollBar.AlwaysOff
            width: 5
            contentItem: Rectangle { radius: 3; color: Theme.scrollbar }
        }

        delegate: Rectangle {
            id: entry
            required property var model
            width: list.width - 8
            height: textColumn.implicitHeight + 20
            radius: 12
            color: entry.model.isRead ? Theme.glassFillLight : Theme.hoverFill
            border.color: entry.model.isRead ? Theme.divider : "#c5d6ff"
            border.width: 1

            readonly property string glyph: {
                switch (entry.model.type) {
                case "response_accepted": return "circle-check"
                case "response_declined": return "circle-x"
                case "event_cancelled": return "calendar-x"
                case "account_pending": return "user-plus"
                default: return "mail"
                }
            }
            readonly property color tone: entry.model.type === "response_accepted" ? Theme.green
                : (entry.model.type === "response_declined" || entry.model.type === "event_cancelled" ? Theme.red : Theme.primary)

            Icon { x: 12; y: 12; name: entry.glyph; size: 20; color: entry.tone }
            Column {
                id: textColumn
                x: 42
                y: 10
                width: parent.width - 54
                spacing: 2
                Text {
                    width: parent.width
                    text: entry.model.title
                    color: Theme.text
                    font.pixelSize: 14
                    font.weight: entry.model.isRead ? Font.Normal : Font.DemiBold
                    wrapMode: Text.WordWrap
                }
                Text {
                    width: parent.width
                    text: entry.model.body
                    visible: text !== ""
                    color: Theme.textSoft
                    font.pixelSize: 13
                    wrapMode: Text.WordWrap
                }
                Text {
                    text: entry.model.timeText
                    color: Theme.textMuted
                    font.pixelSize: 11
                }
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (!entry.model.isRead)
                        Backend.markNotificationRead(entry.model.id)
                    root.itemClicked({ id: entry.model.id, type: entry.model.type, eventId: entry.model.eventId,
                                       invitationId: entry.model.invitationId })
                }
            }
        }
    }

    StateView {
        anchors.fill: parent
        visible: list.count === 0
        compact: true
        kind: "empty"
        icon: "bell"
        title: "Chưa có thông báo"
    }
}
