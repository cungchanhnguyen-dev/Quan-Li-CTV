import QtQuick
import SStudio

// Hộp thoại xác nhận cho thao tác khó hoàn tác (hủy giải, ngưng hoạt động CTV, thu hồi lời mời).
ModalDialog {
    id: root
    property string message
    property string confirmText: "Xác nhận"
    property bool danger: true
    property var confirmAction: null

    function ask(titleText, messageText, confirmLabel, callback) {
        title = titleText
        message = messageText
        confirmText = confirmLabel
        confirmAction = callback
        open()
    }

    dialogWidth: 420

    Text {
        width: parent.width
        text: root.message
        color: Theme.textSoft
        font.pixelSize: 15
        wrapMode: Text.WordWrap
        lineHeight: 1.25
    }

    footer: [
        AppButton { text: "Đóng"; kind: "outline"; onClicked: root.close() },
        AppButton {
            objectName: "confirmOk"
            text: root.confirmText
            kind: root.danger ? "danger" : "primary"
            onClicked: {
                const callback = root.confirmAction
                root.close()
                if (callback)
                    callback()
            }
        }
    ]
}
