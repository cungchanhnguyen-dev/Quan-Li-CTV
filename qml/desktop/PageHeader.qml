import QtQuick
import SStudio

// Phần đầu trang quản lý: tiêu đề, phụ đề, nút tải lại, chuông thông báo, tài khoản và nút hành động chính.
Item {
    id: root
    property string title
    property string subtitle
    property string actionText
    property string actionIcon: "plus"
    signal action()
    signal bellClicked(Item anchor)
    signal accountClicked(Item anchor)

    implicitHeight: 141

    Text {
        y: 21
        anchors.left: parent.left
        anchors.right: refresh.left
        anchors.rightMargin: 20
        text: root.title
        color: Theme.text
        font.pixelSize: 30
        font.weight: Font.Bold
        elide: Text.ElideRight
    }
    Text {
        y: 67
        width: parent.width - 220
        text: root.subtitle
        color: Theme.textSoft
        font.pixelSize: 15
        elide: Text.ElideRight
    }

    // Thẻ tài khoản: ảnh đại diện, tên, vai trò.
    GlassPanel {
        id: account
        anchors.right: parent.right
        y: 14
        width: accountRow.implicitWidth + 22
        height: 45
        radius: 12

        Row {
            id: accountRow
            x: 7
            anchors.verticalCenter: parent.verticalCenter
            spacing: 9
            Avatar {
                size: 33
                anchors.verticalCenter: parent.verticalCenter
                name: Backend.profile.full_name || ""
                source: Backend.profile.avatar_url || ""
            }
            Column {
                anchors.verticalCenter: parent.verticalCenter
                Text {
                    width: Math.min(implicitWidth, 130)
                    text: Backend.profile.full_name || ""
                    color: Theme.text
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                }
                Text { text: "Quản lý"; color: Theme.textMuted; font.pixelSize: 11 }
            }
            Icon {
                anchors.verticalCenter: parent.verticalCenter
                name: "chevron-down"
                size: 16
                color: Theme.textMuted
            }
        }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: root.accountClicked(account)
        }
    }
    IconButton {
        id: bell
        objectName: "headerBell"
        anchors.right: account.left
        anchors.rightMargin: 12
        y: 16
        size: 41
        iconSize: 20
        icon: "bell"
        badge: Backend.unreadCount > 0
        badgeText: Backend.unreadCount > 99 ? "99+" : "" + Backend.unreadCount
        onClicked: root.bellClicked(bell)
    }
    IconButton {
        id: refresh
        objectName: "headerRefresh"
        anchors.right: bell.left
        anchors.rightMargin: 10
        y: 16
        size: 41
        iconSize: 20
        icon: "refresh-cw"
        spinning: Backend.refreshing
        onClicked: Backend.refreshAll()
    }

    AppButton {
        objectName: "headerAction"
        visible: root.actionText !== ""
        anchors.right: parent.right
        y: 82
        implicitHeight: 42
        text: root.actionText
        icon: root.actionIcon
        fontSize: 16
        horizontalPadding: 17
        onClicked: root.action()
    }
}
