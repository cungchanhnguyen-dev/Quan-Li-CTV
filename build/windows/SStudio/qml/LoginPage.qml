import QtQuick
import SStudio

// Màn đăng nhập / đăng ký dùng chung cho quản lý và CTV; vai trò được xác định từ hồ sơ sau khi đăng nhập.
// Tài khoản tự đăng ký luôn là CTV chưa kích hoạt và chỉ dùng được sau khi quản lý duyệt.
Item {
    id: root
    property bool mobile: false
    property string mode: "login"      // "login" | "register"
    property string notice             // thông báo sau khi đăng ký thành công
    property string registerError

    function submit() {
        notice = ""
        Backend.login(email.text, password.text)
    }
    function submitRegistration() {
        registerError = ""
        Backend.registerAccount({
            fullName: regName.text, email: regEmail.text, phone: regPhone.text, specialty: regSpecialty.value,
            password: regPassword.text, passwordConfirm: regPasswordConfirm.text
        })
    }

    Connections {
        target: Backend
        function onActionFinished(action, ok, message) {
            if (action !== "register")
                return
            if (!ok) {
                root.registerError = message
                return
            }
            email.text = regEmail.text
            password.text = ""
            regPassword.text = ""
            regPasswordConfirm.text = ""
            root.notice = message
            root.mode = "login"
        }
    }

    component LinkLine: Row {
        id: line
        property string question
        property string actionLabel
        signal activated()
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: 6
        Text { text: line.question; color: Theme.textMuted; font.pixelSize: 13 }
        Text {
            text: line.actionLabel
            color: Theme.primary
            font.pixelSize: 13
            font.weight: Font.DemiBold
            MouseArea {
                anchors.fill: parent
                anchors.margins: -6
                cursorShape: Qt.PointingHandCursor
                onClicked: line.activated()
            }
        }
    }

    component MessageBox: Rectangle {
        property alias text: boxText.text
        property bool positive: false
        width: parent.width
        height: boxText.implicitHeight + 16
        radius: 10
        color: positive ? Theme.greenBadge : Theme.redBadge
        Text {
            id: boxText
            x: 12
            y: 8
            width: parent.width - 24
            color: parent.positive ? Theme.greenText : Theme.redText
            font.pixelSize: 13
            wrapMode: Text.WordWrap
        }
    }

    // Cuộn được khi cửa sổ thấp (ví dụ bàn phím ảo đang mở).
    Flickable {
        id: scroller
        anchors.fill: parent
        contentHeight: Math.max(height, card.height + 32)
        boundsBehavior: Flickable.StopAtBounds
        clip: true

        GlassPanel {
            id: card
            anchors.horizontalCenter: parent.horizontalCenter
            y: (scroller.contentHeight - height) / 2
            width: Math.min(root.mobile ? 310 : 400, root.width - 24)
            height: column.implicitHeight + 64
            radius: 24

            Column {
                id: column
                x: 30
                y: 32
                width: parent.width - 60
                spacing: 16

                Logo {
                    anchors.horizontalCenter: parent.horizontalCenter
                    markHeight: 44
                    fontSize: 28
                }
                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: root.mode === "register" ? "Đăng ký tài khoản cộng tác viên" : "Quản lý cộng tác viên sự kiện Esports"
                    color: Theme.textSoft
                    font.pixelSize: 14
                    wrapMode: Text.WordWrap
                }
                Item { width: 1; height: 2; visible: root.mode === "login" }

                // --- Chưa cấu hình backend ---
                Column {
                    width: parent.width
                    spacing: 10
                    visible: !Backend.configured
                    Icon { name: "cloud-off"; size: 34; color: Theme.amber; anchors.horizontalCenter: parent.horizontalCenter }
                    Text {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        text: "Chưa cấu hình backend"
                        color: Theme.text
                        font.pixelSize: 17
                        font.weight: Font.DemiBold
                    }
                    Text {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WordWrap
                        text: "Tạo file config/app-config.json từ app-config.example.json (Supabase URL và anon key) rồi build lại, hoặc đặt app-config.json cạnh file chạy. Xem README."
                        color: Theme.textMuted
                        font.pixelSize: 13
                        lineHeight: 1.2
                    }
                }

                // --- Đang khôi phục phiên ---
                StateView {
                    width: parent.width
                    height: 120
                    visible: Backend.configured && Backend.sessionState === "restoring"
                    kind: "loading"
                    title: "Đang khôi phục phiên đăng nhập..."
                    compact: true
                }

                // --- Form đăng nhập ---
                Column {
                    width: parent.width
                    spacing: 14
                    visible: Backend.configured && Backend.sessionState === "signedOut" && root.mode === "login"

                    AppTextField {
                        id: email
                        objectName: "loginEmail"
                        width: parent.width
                        label: "Email"
                        icon: "mail"
                        placeholder: "ban@example.com"
                        fieldHeight: 44
                        inputMethodHints: Qt.ImhEmailCharactersOnly | Qt.ImhNoAutoUppercase
                        onAccepted: password.field.forceActiveFocus()
                    }
                    AppTextField {
                        id: password
                        objectName: "loginPassword"
                        width: parent.width
                        label: "Mật khẩu"
                        icon: "lock"
                        placeholder: "Nhập mật khẩu"
                        fieldHeight: 44
                        echoMode: TextInput.Password
                        onAccepted: root.submit()
                    }
                    MessageBox { visible: Backend.authError !== ""; text: Backend.authError }
                    MessageBox { visible: root.notice !== "" && Backend.authError === ""; text: root.notice; positive: true }
                    AppButton {
                        objectName: "loginButton"
                        width: parent.width
                        implicitHeight: 46
                        text: Backend.signingIn ? "Đang đăng nhập..." : "Đăng nhập"
                        busy: Backend.signingIn
                        fontSize: 17
                        onClicked: root.submit()
                    }
                    LinkLine {
                        question: "Chưa có tài khoản?"
                        actionLabel: "Đăng ký"
                        onActivated: { root.registerError = ""; root.mode = "register" }
                    }
                    Text {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WordWrap
                        text: "Quên mật khẩu hãy liên hệ quản lý Studio."
                        color: Theme.textMuted
                        font.pixelSize: 12
                    }
                }

                // --- Form đăng ký ---
                Column {
                    width: parent.width
                    spacing: 10
                    visible: Backend.configured && Backend.sessionState === "signedOut" && root.mode === "register"

                    AppTextField {
                        id: regName
                        objectName: "regName"
                        width: parent.width
                        label: "Họ và tên"
                        icon: "user"
                        placeholder: "Ví dụ: Lê Minh Anh"
                        maximumLength: 120
                    }
                    AppTextField {
                        id: regEmail
                        objectName: "regEmail"
                        width: parent.width
                        label: "Email"
                        icon: "mail"
                        placeholder: "ban@example.com"
                        inputMethodHints: Qt.ImhEmailCharactersOnly | Qt.ImhNoAutoUppercase
                    }
                    AppTextField {
                        id: regPhone
                        objectName: "regPhone"
                        width: parent.width
                        label: "Số điện thoại (không bắt buộc)"
                        icon: "phone"
                        placeholder: "09xx xxx xxx"
                        maximumLength: 30
                        inputMethodHints: Qt.ImhDialableCharactersOnly
                    }
                    SelectField {
                        id: regSpecialty
                        objectName: "regSpecialty"
                        width: parent.width
                        label: "Chuyên môn (không bắt buộc)"
                        placeholder: "Chọn chuyên môn"
                        options: Backend.specialties
                        emptyOptionText: "Chưa chọn"
                        onActivated: v => value = v
                    }
                    AppTextField {
                        id: regPassword
                        objectName: "regPassword"
                        width: parent.width
                        label: "Mật khẩu (tối thiểu 6 ký tự)"
                        icon: "lock"
                        echoMode: TextInput.Password
                    }
                    AppTextField {
                        id: regPasswordConfirm
                        objectName: "regPasswordConfirm"
                        width: parent.width
                        label: "Nhập lại mật khẩu"
                        icon: "lock"
                        echoMode: TextInput.Password
                        onAccepted: root.submitRegistration()
                    }
                    MessageBox { visible: root.registerError !== ""; text: root.registerError }
                    Item { width: 1; height: 2 }
                    AppButton {
                        objectName: "regSubmit"
                        width: parent.width
                        implicitHeight: 44
                        text: Backend.busy ? "Đang đăng ký..." : "Đăng ký"
                        icon: "user-plus"
                        busy: Backend.busy
                        onClicked: root.submitRegistration()
                    }
                    Text {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WordWrap
                        text: "Tài khoản mới cần quản lý kích hoạt trước khi đăng nhập được."
                        color: Theme.textMuted
                        font.pixelSize: 12
                    }
                    LinkLine {
                        question: "Đã có tài khoản?"
                        actionLabel: "Đăng nhập"
                        onActivated: root.mode = "login"
                    }
                }
            }
        }
    }
}
