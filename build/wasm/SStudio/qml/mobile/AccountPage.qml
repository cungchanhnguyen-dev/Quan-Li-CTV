import QtQuick
import SStudio

// "Tài khoản" của CTV: hồ sơ (do quản lý cập nhật), đổi mật khẩu và đăng xuất.
Item {
    id: page
    property var shell

    GlassPanel {
        x: 11
        y: 6
        width: parent.width - 22
        height: column.implicitHeight + 40
        radius: 16

        Column {
            id: column
            x: 18
            y: 20
            width: parent.width - 36
            spacing: 14

            Avatar {
                anchors.horizontalCenter: parent.horizontalCenter
                size: 76
                name: Backend.profile.full_name || ""
                source: Backend.profile.avatar_url || ""
            }
            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: Backend.profile.full_name || ""
                color: Theme.text
                font.pixelSize: 21
                font.weight: Font.DemiBold
                wrapMode: Text.WordWrap
            }
            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: "Cộng tác viên"
                color: Theme.primary
                font.pixelSize: 13
            }
            Rectangle { width: parent.width; height: 1; color: Theme.divider }
            InfoRow { icon: "mail"; text: Backend.profile.email || ""; fontSize: 15; maxTextWidth: column.width - 40 }
            InfoRow { icon: "phone"; text: Backend.profile.phone || "Chưa có số điện thoại"; fontSize: 15; maxTextWidth: column.width - 40 }
            InfoRow {
                icon: Theme.roleIcon(Backend.profile.specialty || "")
                text: Backend.profile.specialty || "Chưa có chuyên môn"
                fontSize: 15
                maxTextWidth: column.width - 40
            }
            Text {
                width: parent.width
                text: "Thông tin hồ sơ do quản lý Studio cập nhật."
                color: Theme.textMuted
                font.pixelSize: 12
                wrapMode: Text.WordWrap
            }
            Row {
                spacing: 8
                Rectangle {
                    width: 8; height: 8; radius: 4
                    color: Backend.realtimeConnected ? Theme.green : Theme.amber
                    anchors.verticalCenter: parent.verticalCenter
                }
                Text {
                    text: Backend.realtimeConnected ? "Đang đồng bộ trực tiếp" : "Đang kết nối lại..."
                    color: Theme.textMuted
                    font.pixelSize: 12
                }
            }
            AppButton {
                objectName: "changePasswordButton"
                width: parent.width
                implicitHeight: 44
                kind: "outline"
                icon: "lock"
                text: "Đổi mật khẩu"
                onClicked: passwordDialog.openDialog()
            }
            AppButton {
                width: parent.width
                implicitHeight: 44
                kind: "danger"
                icon: "log-out"
                text: "Đăng xuất"
                onClicked: Backend.logout()
            }
        }
    }

    ChangePasswordDialog { id: passwordDialog }
}
