import QtQuick
import SStudio

// Chi tiết một giải: thông tin, tình trạng phản hồi và danh sách lời mời (cập nhật realtime).
ModalDialog {
    id: root
    property var shell
    property string eventId
    // Phụ thuộc Backend.revision để tự tính lại khi CTV phản hồi.
    readonly property var event: { Backend.revision; return eventId !== "" ? Backend.eventById(eventId) : ({}) }
    readonly property var invitations: { Backend.revision; return eventId !== "" ? Backend.invitationsForEvent(eventId) : [] }
    readonly property bool open_: event.id !== undefined && !event.cancelled && !event.isPast

    function openFor(id) {
        eventId = id
        open()
    }

    title: event.name || "Giải đấu"
    subtitle: (event.category || "") + (event.cancelled ? " · ĐÃ HỦY" : "")
    dialogWidth: 640

    Flow {
        width: parent.width
        spacing: 18
        InfoRow { icon: "calendar"; text: (root.event.dateText || "") + " · " + (root.event.timeText || ""); fontSize: 14 }
        InfoRow { icon: "map-pin"; text: root.event.venue || ""; fontSize: 14 }
        InfoRow { icon: "timer"; text: "Hạn phản hồi: " + (root.event.deadlineText || ""); fontSize: 14 }
        InfoRow { icon: "briefcase"; text: "Cần: " + (root.event.positionsText || ""); fontSize: 14 }
    }

    ResponseBar {
        width: parent.width
        accepted: root.event.accepted || 0
        declined: root.event.declined || 0
        pending: root.event.pending || 0
    }

    Text {
        text: "Lời mời đã gửi (" + root.invitations.length + ")"
        color: Theme.text
        font.pixelSize: 15
        font.weight: Font.DemiBold
    }

    StateView {
        width: parent.width
        height: 110
        visible: root.invitations.length === 0
        compact: true
        kind: "empty"
        icon: "send"
        title: "Chưa gửi lời mời nào"
    }

    Column {
        width: parent.width
        spacing: 6
        Repeater {
            model: root.invitations
            delegate: Rectangle {
                id: entry
                required property var modelData
                readonly property string note: modelData.status === "declined" && modelData.declineReason !== ""
                    ? "Lý do: " + modelData.declineReason : modelData.conflictText
                width: parent.width
                height: note !== "" ? 76 : 54
                radius: 12
                color: Theme.glassFillLight
                border.color: Theme.glassBorder

                Avatar { x: 12; y: 8; size: 38; name: entry.modelData.fullName || ""; source: entry.modelData.avatarUrl || "" }
                Column {
                    x: 62
                    y: 8
                    width: parent.width - 62 - 220
                    spacing: 1
                    Text {
                        width: parent.width
                        text: entry.modelData.fullName || "(CTV)"
                        color: Theme.text
                        font.pixelSize: 15
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                    }
                    Text {
                        width: parent.width
                        text: entry.modelData.position + (entry.modelData.respondedText !== "" ? " · phản hồi " + entry.modelData.respondedText : "")
                              + (entry.modelData.emailText !== "" ? " · " + entry.modelData.emailText : "")
                        color: Theme.textMuted
                        font.pixelSize: 12
                        elide: Text.ElideRight
                    }
                }
                StatusBadge {
                    anchors.right: removeButton.left
                    anchors.rightMargin: 8
                    y: 12
                    fontSize: 12
                    statusKey: entry.modelData.status
                }
                IconButton {
                    id: removeButton
                    anchors.right: parent.right
                    anchors.rightMargin: 8
                    y: 10
                    size: 34
                    framed: false
                    icon: "trash"
                    iconColor: Theme.red
                    visible: root.open_
                    onClicked: root.shell.confirm("Thu hồi lời mời",
                        "Thu hồi lời mời của " + entry.modelData.fullName + " cho giải \"" + root.event.name + "\"?",
                        "Thu hồi", () => Backend.removeInvitation(entry.modelData.id))
                }
                Row {
                    visible: entry.note !== ""
                    x: 62
                    y: 50
                    spacing: 7
                    Icon {
                        name: entry.modelData.status === "declined" ? "info" : "triangle-alert"
                        size: 15
                        color: entry.modelData.status === "declined" ? Theme.red : Theme.amber
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Text {
                        width: entry.width - 100
                        text: entry.note
                        color: entry.modelData.status === "declined" ? Theme.redText : Theme.amberText
                        font.pixelSize: 12
                        elide: Text.ElideRight
                    }
                }
            }
        }
    }

    // Giải bị xóa (từ hộp thoại này hoặc nơi khác) thì không còn gì để xem.
    Connections {
        target: Backend
        enabled: root.opened
        function onActionFinished(action, ok) {
            if (action === "deleteEvent" && ok)
                root.close()
        }
    }

    footer: [
        AppButton {
            objectName: "eventDelete"
            text: "Xóa giải"
            kind: "danger"
            icon: "trash"
            onClicked: root.shell.confirmDeleteEvent(root.eventId, root.event.name)
        },
        AppButton {
            visible: root.open_
            text: "Hủy giải"
            kind: "danger"
            icon: "calendar-x"
            onClicked: root.shell.confirm("Hủy giải đấu",
                "Hủy giải \"" + root.event.name + "\"? Các CTV đã được mời sẽ nhận thông báo. Thao tác này không hoàn tác được.",
                "Hủy giải", () => Backend.cancelEvent(root.eventId))
        },
        AppButton {
            visible: !root.event.cancelled
            text: "Sửa"
            kind: "outline"
            icon: "pencil"
            onClicked: { root.close(); root.shell.openEventForm(root.eventId) }
        },
        AppButton {
            visible: root.open_
            text: "Mời CTV"
            icon: "send"
            onClicked: { root.close(); root.shell.openInvite(root.eventId, "") }
        }
    ]
}
