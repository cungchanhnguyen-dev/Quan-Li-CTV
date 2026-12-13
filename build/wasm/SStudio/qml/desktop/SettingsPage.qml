import QtQuick
import QtQuick.Controls.Basic
import SStudio

// Trang "Cài đặt": tài khoản đang đăng nhập, kết nối backend và phân quyền các tài khoản.
Item {
    id: page
    property var shell
    readonly property string title: "Cài đặt"
    readonly property string subtitle: "Tài khoản quản lý, phân quyền và kết nối máy chủ."
    readonly property string actionText: ""
    function triggerAction() {}

    component Line: Row {
        property string caption
        property string value
        property color valueColor: Theme.text
        spacing: 12
        Text { width: 130; text: parent.caption; color: Theme.textMuted; font.pixelSize: 15 }
        Text {
            width: Math.min(implicitWidth, accountPanel.width - 190)
            text: parent.value
            color: parent.valueColor
            font.pixelSize: 15
            elide: Text.ElideMiddle
        }
    }

    component Chip: Rectangle {
        property alias text: chipText.text
        property color tone: Theme.primary
        property color fill: Theme.chipFill
        anchors.verticalCenter: parent.verticalCenter
        width: chipText.implicitWidth + 18
        height: 24
        radius: 9
        color: fill
        Text { id: chipText; anchors.centerIn: parent; color: parent.tone; font.pixelSize: 12; font.weight: Font.Medium }
    }

    GlassPanel {
        id: accountPanel
        x: -4
        width: 392
        height: 232
        radius: 20

        Avatar { x: 24; y: 24; size: 64; name: Backend.profile.full_name || ""; source: Backend.profile.avatar_url || "" }
        Column {
            x: 108
            y: 28
            width: parent.width - 124
            spacing: 4
            Text {
                width: parent.width
                text: Backend.profile.full_name || "(chưa có tên)"
                color: Theme.text
                font.pixelSize: 22
                font.weight: Font.DemiBold
                elide: Text.ElideRight
            }
            Text { text: "Quản lý"; color: Theme.primary; font.pixelSize: 14 }
        }
        Column {
            x: 24
            y: 112
            spacing: 10
            Line { caption: "Email"; value: Backend.profile.email || "" }
            Line { caption: "Số điện thoại"; value: Backend.profile.phone || "—" }
        }
        Row {
            x: 24
            y: 178
            spacing: 10
            AppButton {
                objectName: "changePasswordButton"
                implicitHeight: 38
                fontSize: 14
                kind: "outline"
                icon: "lock"
                text: "Đổi mật khẩu"
                onClicked: passwordDialog.openDialog()
            }
            AppButton {
                implicitHeight: 38
                fontSize: 14
                kind: "danger"
                icon: "log-out"
                text: "Đăng xuất"
                onClicked: Backend.logout()
            }
        }
    }

    GlassPanel {
        x: -4
        anchors.top: accountPanel.bottom
        anchors.topMargin: 16
        width: accountPanel.width
        height: 196
        radius: 20

        Text { x: 24; y: 18; text: "Kết nối máy chủ"; color: Theme.text; font.pixelSize: 19; font.weight: Font.DemiBold }
        Column {
            x: 24
            y: 58
            spacing: 10
            Line { caption: "Máy chủ"; value: Backend.backendHost }
            Line { caption: "Nguồn cấu hình"; value: Backend.configSource }
            Line {
                caption: "Đồng bộ trực tiếp"
                value: Backend.realtimeConnected ? "Đang kết nối" : "Mất kết nối"
                valueColor: Backend.realtimeConnected ? Theme.greenText : Theme.amberText
            }
        }
        AppButton {
            x: 24
            y: 144
            implicitHeight: 36
            fontSize: 14
            kind: "outline"
            icon: "refresh-cw"
            text: "Tải lại dữ liệu"
            busy: Backend.refreshing
            onClicked: Backend.refreshAll()
        }
    }

    // --- Tài khoản và phân quyền ---
    GlassPanel {
        id: accountsPanel
        x: accountPanel.x + accountPanel.width + 16
        width: parent.width + 5 - x
        height: parent.height
        radius: 20

        Row {
            x: 22
            y: 16
            spacing: 12
            Text {
                text: "Tài khoản và phân quyền"
                color: Theme.text
                font.pixelSize: 19
                font.weight: Font.DemiBold
            }
            Chip {
                visible: Backend.pendingAccountCount > 0
                text: Backend.pendingAccountCount + " chưa kích hoạt"
                tone: Theme.amberText
                fill: Theme.amberBadge
            }
        }
        Text {
            x: 22
            y: 46
            width: parent.width - 44
            text: "Kích hoạt tài khoản mới đăng ký, cấp hoặc thu quyền quản lý."
            color: Theme.textMuted
            font.pixelSize: 13
            elide: Text.ElideRight
        }

        ListView {
            id: accountList
            objectName: "accountList"
            x: 14
            y: 76
            width: parent.width - 24
            height: parent.height - y - 10
            clip: true
            model: Backend.accounts
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: ScrollBar {
                policy: accountList.contentHeight > accountList.height ? ScrollBar.AlwaysOn : ScrollBar.AlwaysOff
                width: 6
                contentItem: Rectangle { radius: 3; color: Theme.scrollbar; opacity: 0.8 }
            }

            delegate: Item {
                id: entry
                required property int index
                required property var model
                width: accountList.width - 10
                height: 56
                opacity: model.isActive ? 1 : 0.8

                Avatar {
                    x: 8
                    anchors.verticalCenter: parent.verticalCenter
                    size: 38
                    name: entry.model.fullName
                }
                Column {
                    x: 58
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 58 - badges.width - 12
                    spacing: 1
                    Text {
                        width: parent.width
                        text: (entry.model.fullName || "(chưa có tên)") + (entry.model.isSelf ? "  (bạn)" : "")
                        color: Theme.text
                        font.pixelSize: 15
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                    }
                    Text {
                        width: parent.width
                        text: entry.model.email
                        color: Theme.textMuted
                        font.pixelSize: 12
                        elide: Text.ElideMiddle
                    }
                }
                Row {
                    id: badges
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    height: 34
                    spacing: 8
                    Chip {
                        visible: !entry.model.isActive
                        text: "Chưa kích hoạt"
                        tone: Theme.amberText
                        fill: Theme.amberBadge
                    }
                    Chip {
                        text: entry.model.role === "manager" ? "Quản lý" : "CTV"
                        tone: entry.model.role === "manager" ? Theme.primary : Theme.textSoft
                        fill: entry.model.role === "manager" ? Theme.chipFill : Theme.greyBadge
                    }
                    IconButton {
                        id: kebab
                        objectName: "accountMenu" + entry.index
                        anchors.verticalCenter: parent.verticalCenter
                        size: 32
                        iconSize: 22
                        framed: false
                        icon: "ellipsis-vertical"
                        // Không ai tự đổi quyền hay tự ngưng tài khoản của mình.
                        opacity: entry.model.isSelf ? 0 : 1
                        enabled: !entry.model.isSelf
                        onClicked: {
                            accountMenu.row = { id: entry.model.id, fullName: entry.model.fullName || entry.model.email,
                                                role: entry.model.role, isActive: entry.model.isActive }
                            accountMenu.openAt(kebab)
                        }
                    }
                }
                Rectangle {
                    visible: entry.index < accountList.count - 1
                    x: 58
                    width: parent.width - 58
                    height: 1
                    anchors.bottom: parent.bottom
                    color: Theme.divider
                    opacity: 0.8
                }
            }
        }
    }

    PopupMenu {
        id: accountMenu
        objectName: "accountMenu"
        property var row: ({})
        menuWidth: 260
        entries: {
            const list = row.isActive ? [
                row.role === "manager" ? { key: "demote", text: "Chuyển thành cộng tác viên", icon: "user" }
                                       : { key: "promote", text: "Cấp quyền quản lý", icon: "shield-check" },
                { key: "deactivate", text: "Ngưng hoạt động", icon: "user-x", danger: true }
            ] : [{ key: "activate", text: "Kích hoạt tài khoản", icon: "user-check" }]
            // Chỉ xóa được tài khoản đăng nhập của CTV (hàm remove_ctv_login); tài khoản quản lý phải chuyển thành CTV trước.
            if (row.role !== "manager")
                list.push({ key: "delete", text: "Xóa tài khoản", icon: "trash", danger: true })
            return list
        }
        onTriggered: key => {
            const target = row
            if (key === "activate") {
                Backend.setCtvActive(target.id, true)
            } else if (key === "promote") {
                page.shell.confirm("Cấp quyền quản lý",
                                   target.fullName + " sẽ xem và sửa được toàn bộ CTV, giải đấu, lời mời và phân quyền các tài khoản khác.",
                                   "Cấp quyền", () => Backend.setAccountRole(target.id, "manager"))
            } else if (key === "demote") {
                page.shell.confirm("Thu quyền quản lý",
                                   target.fullName + " sẽ trở thành cộng tác viên và chỉ còn thấy lời mời của chính mình.",
                                   "Thu quyền", () => Backend.setAccountRole(target.id, "ctv"))
            } else if (key === "deactivate") {
                page.shell.confirm("Ngưng hoạt động tài khoản",
                                   target.fullName + " sẽ không đăng nhập được cho tới khi được kích hoạt lại.",
                                   "Ngưng hoạt động", () => Backend.setCtvActive(target.id, false))
            } else if (key === "delete") {
                page.shell.confirm("Xóa tài khoản",
                                   "Xóa tài khoản đăng nhập của " + target.fullName + "? Người này sẽ không đăng nhập được nữa. "
                                   + "Thông tin CTV (hồ sơ, email, ảnh CCCD, lời mời) vẫn giữ nguyên trong Quản lý CTV.",
                                   "Xóa tài khoản", () => Backend.removeCtvLogin(target.id))
            }
        }
    }

    ChangePasswordDialog { id: passwordDialog }
}
