import QtQuick
import QtQuick.Controls.Basic
import SStudio

// Màn chi tiết một lời mời: thông tin giải, vị trí, hạn phản hồi, cảnh báo trùng lịch và nút phản hồi.
Item {
    id: root
    property var shell
    property string invitationId
    property bool opened: false
    // Tự tính lại khi dữ liệu đổi (ví dụ giải bị hủy trong lúc đang xem).
    readonly property var invitation: { Backend.revision; return invitationId !== "" ? Backend.myInvitationById(invitationId) : ({}) }
    readonly property bool exists: invitation.id !== undefined

    function openFor(id) {
        invitationId = id
        opened = true
        forceActiveFocus()
    }
    function close() { opened = false }

    parent: Theme.overlay
    anchors.fill: parent
    z: 90
    visible: opened
    Keys.onEscapePressed: close()
    Keys.onBackPressed: close()

    AppBackground { anchors.fill: parent }
    MouseArea { anchors.fill: parent }

    Item {
        id: topBar
        width: parent.width
        height: 64
        IconButton { x: 11; y: 16; size: 37; icon: "arrow-left"; onClicked: root.close() }
        Text {
            anchors.centerIn: parent
            text: "Chi tiết lời mời"
            color: Theme.text
            font.pixelSize: 18
            font.weight: Font.DemiBold
        }
    }

    StateView {
        anchors.fill: parent
        anchors.topMargin: 64
        visible: !root.exists
        kind: "empty"
        icon: "mail"
        title: "Lời mời không còn tồn tại"
        message: "Lời mời có thể đã bị quản lý thu hồi."
        actionText: "Quay lại"
        onAction: root.close()
    }

    Flickable {
        id: scroller
        visible: root.exists
        anchors.top: topBar.bottom
        anchors.bottom: actions.top
        anchors.bottomMargin: 8
        width: parent.width
        contentHeight: column.implicitHeight + 16
        clip: true

        Column {
            id: column
            x: 15
            width: parent.width - 30
            spacing: 14

            EventCover {
                width: parent.width
                height: width * 0.5
                radius: 14
                source: root.invitation.coverUrl || ""
            }
            StatusBadge { statusKey: root.invitation.statusKey || "pending"; fontSize: 13 }
            Text {
                width: parent.width
                text: root.invitation.eventName || ""
                color: Theme.text
                font.pixelSize: 24
                font.weight: Font.DemiBold
                wrapMode: Text.WordWrap
            }
            Text {
                text: root.invitation.category || ""
                color: Theme.primary
                font.pixelSize: 14
            }

            GlassPanel {
                width: parent.width
                height: rows.implicitHeight + 32
                radius: 14
                Column {
                    id: rows
                    x: 16
                    y: 16
                    width: parent.width - 32
                    spacing: 13
                    InfoRow { icon: "calendar"; text: root.invitation.dateText || ""; fontSize: 16; maxTextWidth: rows.width - 40 }
                    InfoRow { icon: "clock"; text: root.invitation.timeText || ""; fontSize: 16; maxTextWidth: rows.width - 40 }
                    InfoRow { icon: "map-pin"; text: root.invitation.venue || ""; fontSize: 16; maxTextWidth: rows.width - 40 }
                    InfoRow { icon: "briefcase"; text: "Vị trí: " + (root.invitation.position || ""); fontSize: 16; maxTextWidth: rows.width - 40 }
                    InfoRow { icon: "timer"; text: "Hạn phản hồi: " + (root.invitation.deadlineText || ""); fontSize: 16; maxTextWidth: rows.width - 40 }
                }
            }

            Rectangle {
                visible: (root.invitation.conflictText || "") !== ""
                width: parent.width
                height: conflict.implicitHeight + 20
                radius: 12
                color: Theme.amberBadge
                Icon { x: 12; y: 11; name: "triangle-alert"; size: 18; color: Theme.amberText }
                Text {
                    id: conflict
                    x: 40
                    y: 10
                    width: parent.width - 52
                    text: root.invitation.conflictText || ""
                    color: Theme.amberText
                    font.pixelSize: 13
                    wrapMode: Text.WordWrap
                }
            }

            Text {
                visible: root.invitation.status === "declined" && (root.invitation.declineReason || "") !== ""
                width: parent.width
                text: "Lý do bạn đã gửi: " + (root.invitation.declineReason || "")
                color: Theme.textSoft
                font.pixelSize: 14
                wrapMode: Text.WordWrap
            }
            Text {
                visible: root.exists && !root.invitation.canRespond && root.invitation.status === "pending"
                width: parent.width
                text: root.invitation.statusKey === "cancelled" ? "Giải đã bị hủy nên không cần phản hồi."
                                                               : "Đã quá hạn phản hồi. Liên hệ quản lý nếu bạn vẫn muốn tham gia."
                color: Theme.textMuted
                font.pixelSize: 14
                wrapMode: Text.WordWrap
            }
        }
    }

    Row {
        id: actions
        visible: root.exists && root.invitation.canRespond === true
        x: 15
        width: parent.width - 30
        height: visible ? 47 : 0
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 22
        spacing: 12
        AppButton {
            width: (parent.width - 12) * 0.52
            implicitHeight: 47
            text: "Đồng ý"
            icon: "check"
            fontSize: 17
            busy: Backend.busy
            onClicked: root.shell.accept(root.invitation)
        }
        AppButton {
            width: (parent.width - 12) * 0.48
            implicitHeight: 47
            text: "Từ chối"
            icon: "x"
            kind: "outline"
            fontSize: 17
            enabled: !Backend.busy
            onClicked: root.shell.askDecline(root.invitation)
        }
    }
}
