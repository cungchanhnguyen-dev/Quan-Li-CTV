import QtQuick
import SStudio

// Đổi mật khẩu của tài khoản đang đăng nhập (dùng chung cho bản quản lý và app CTV).
ModalDialog {
    id: root
    property string problem

    function openDialog() {
        current.text = ""
        next.text = ""
        confirm.text = ""
        problem = ""
        open()
        current.field.forceActiveFocus()
    }
    function submit() {
        problem = ""
        Backend.changePassword(current.text, next.text, confirm.text)
    }

    title: "Đổi mật khẩu"
    dialogWidth: 420

    Connections {
        target: Backend
        enabled: root.opened
        function onActionFinished(action, ok, message) {
            if (action !== "changePassword")
                return
            if (ok)
                root.close()
            else
                root.problem = message
        }
    }

    AppTextField {
        id: current
        objectName: "passwordCurrent"
        width: parent.width
        label: "Mật khẩu hiện tại"
        icon: "lock"
        echoMode: TextInput.Password
        onAccepted: next.field.forceActiveFocus()
    }
    AppTextField {
        id: next
        objectName: "passwordNew"
        width: parent.width
        label: "Mật khẩu mới (tối thiểu 6 ký tự)"
        icon: "lock"
        echoMode: TextInput.Password
        onAccepted: confirm.field.forceActiveFocus()
    }
    AppTextField {
        id: confirm
        objectName: "passwordConfirm"
        width: parent.width
        label: "Nhập lại mật khẩu mới"
        icon: "lock"
        echoMode: TextInput.Password
        onAccepted: root.submit()
    }
    // Lỗi hiện trong thân hộp thoại (chân hộp thoại quá hẹp trên điện thoại).
    Text {
        width: parent.width
        visible: root.problem !== ""
        text: root.problem
        color: Theme.redText
        font.pixelSize: 13
        wrapMode: Text.WordWrap
    }

    footer: [
        AppButton { text: "Hủy"; kind: "outline"; onClicked: root.close() },
        AppButton {
            objectName: "passwordSubmit"
            text: "Đổi mật khẩu"
            icon: "check"
            busy: Backend.busy
            onClicked: root.submit()
        }
    ]
}
