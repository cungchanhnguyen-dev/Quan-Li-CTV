import QtQuick
import SStudio

// Thêm CTV mới (tạo tài khoản đăng nhập) hoặc sửa thông tin CTV.
ModalDialog {
    id: root
    property string ctvId
    readonly property bool editing: ctvId !== ""
    // Đường link ảnh đại diện sẽ lưu cùng hồ sơ; rỗng = không có ảnh (hiện chữ cái đầu của tên).
    property string avatarUrl
    property string savedAvatarUrl

    function openFor(row) {
        ctvId = row ? row.id : ""
        savedAvatarUrl = row ? (row.avatarUrl || "") : ""
        avatarUrl = savedAvatarUrl
        fullName.text = row ? row.fullName : ""
        email.text = row ? (row.email || "") : ""
        password.text = ""
        phone.text = row ? (row.phone || "") : ""
        roles = []
        addRole(row ? (row.specialty || "") : "")
        open()
        fullName.field.forceActiveFocus()
    }
    function submit() {
        errorText = ""
        addRole(roleInput.text) // vai trò đang gõ dở mà chưa bấm "Thêm" cũng được lưu
        const form = {
            fullName: fullName.text, email: email.text, password: password.text,
            phone: phone.text, specialty: roles.join(", ")
        }
        if (avatarUrl !== savedAvatarUrl)   // ảnh không đổi thì không gửi, để không đụng tới ảnh đang có
            form.avatarUrl = avatarUrl
        Backend.saveCtv(ctvId, form)
    }

    // Vai trò của CTV: nhập tự do, một người có thể có nhiều vai trò. Lưu thành chuỗi "A, B".
    property var roles: []
    function addRole(text) {
        const next = roles.slice()
        for (const part of String(text).split(",")) {
            const role = part.trim().replace(/\s+/g, " ")
            if (role !== "" && !next.some(r => r.toLowerCase() === role.toLowerCase()))
                next.push(role)
        }
        roles = next
        roleInput.text = ""
    }
    function removeRole(index) {
        const next = roles.slice()
        next.splice(index, 1)
        roles = next
    }
    // Gợi ý: các vai trò đang có CTV khác dùng mà người này chưa có.
    readonly property var roleSuggestions: Backend.specialties.filter(s => !roles.some(r => r.toLowerCase() === s.toLowerCase()))

    title: editing ? "Sửa thông tin CTV" : "Thêm cộng tác viên"
    subtitle: editing ? "" : "Tạo tài khoản đăng nhập cho CTV. Gửi email và mật khẩu tạm cho CTV để đăng nhập app."
    dialogWidth: 470

    Connections {
        target: Backend
        enabled: root.opened
        function onActionFinished(action, ok, message) {
            if (action !== "saveCtv")
                return
            if (ok)
                root.close()
            else
                root.errorText = message
        }
        function onAvatarUploadFinished(ok, url, error) {
            root.errorText = ok ? "" : error
            if (ok)
                root.avatarUrl = url
        }
    }

    // Ảnh đại diện: chọn ảnh là tải lên ngay để xem trước; hồ sơ chỉ đổi khi bấm lưu.
    Row {
        width: parent.width
        spacing: 14
        Avatar {
            id: avatarPreview
            objectName: "ctvAvatarPreview"
            size: 64
            name: fullName.text
            source: root.avatarUrl
        }
        Column {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6
            Text { text: "Ảnh đại diện"; color: Theme.textSoft; font.pixelSize: 13; font.weight: Font.Medium }
            Row {
                spacing: 8
                AppButton {
                    objectName: "ctvAvatarPick"
                    text: Backend.uploadingCover ? "Đang tải lên..." : (root.avatarUrl !== "" ? "Đổi ảnh" : "Chọn ảnh")
                    icon: "camera"
                    kind: "outline"
                    implicitHeight: 34
                    fontSize: 13
                    busy: Backend.uploadingCover
                    onClicked: { root.errorText = ""; Backend.pickCtvAvatar() }
                }
                AppButton {
                    objectName: "ctvAvatarClear"
                    visible: root.avatarUrl !== ""
                    text: "Bỏ ảnh"
                    kind: "outline"
                    implicitHeight: 34
                    fontSize: 13
                    enabled: !Backend.uploadingCover
                    onClicked: root.avatarUrl = ""
                }
            }
        }
    }

    AppTextField { id: fullName; objectName: "ctvName"; width: parent.width; label: "Họ và tên"; placeholder: "Ví dụ: Lê Minh Anh"; icon: "user" }
    AppTextField {
        id: email
        objectName: "ctvEmail"
        width: parent.width
        label: root.editing ? "Email" : "Email đăng nhập"
        placeholder: "ctv@example.com"
        icon: "mail"
    }
    // Mật khẩu chỉ cần khi tạo tài khoản mới; sửa thông tin thì email chỉ là thông tin của CTV.
    AppTextField {
        id: password
        objectName: "ctvPassword"
        visible: !root.editing
        width: parent.width
        label: "Mật khẩu tạm (tối thiểu 6 ký tự)"
        placeholder: "Mật khẩu để CTV đăng nhập lần đầu"
        icon: "lock"
        echoMode: TextInput.Password
    }
    AppTextField { id: phone; objectName: "ctvPhone"; width: parent.width; label: "Số điện thoại"; placeholder: "09xx xxx xxx"; icon: "phone" }
    Column {
        width: parent.width
        spacing: 8

        Text { text: "Vai trò"; color: Theme.textSoft; font.pixelSize: 13; font.weight: Font.Medium }
        Flow {
            visible: root.roles.length > 0
            width: parent.width
            spacing: 6
            Repeater {
                model: root.roles
                delegate: Rectangle {
                    id: chip
                    required property int index
                    required property string modelData
                    width: Math.min(chipText.implicitWidth + 46, parent.width)
                    height: 30
                    radius: 15
                    color: Theme.chipFill
                    Text {
                        id: chipText
                        x: 13
                        width: parent.width - 46
                        anchors.verticalCenter: parent.verticalCenter
                        text: chip.modelData
                        color: Theme.primaryDeep
                        font.pixelSize: 13
                        font.weight: Font.Medium
                        elide: Text.ElideRight
                    }
                    IconButton {
                        objectName: "ctvRoleRemove" + chip.index
                        anchors.right: parent.right
                        anchors.rightMargin: 2
                        anchors.verticalCenter: parent.verticalCenter
                        size: 26
                        iconSize: 14
                        framed: false
                        icon: "x"
                        iconColor: Theme.primaryDeep
                        onClicked: root.removeRole(chip.index)
                    }
                }
            }
        }
        Row {
            width: parent.width
            spacing: 8
            AppTextField {
                id: roleInput
                objectName: "ctvRoleInput"
                width: parent.width - addRoleButton.width - parent.spacing
                placeholder: "Nhập vai trò, ví dụ: MC, Trọng tài"
                icon: "briefcase"
                maximumLength: 60
                onAccepted: root.addRole(text)
            }
            AppButton {
                id: addRoleButton
                objectName: "ctvRoleAdd"
                implicitHeight: 40
                fontSize: 14
                kind: "outline"
                icon: "plus"
                text: "Thêm"
                onClicked: root.addRole(roleInput.text)
            }
        }
        Flow {
            visible: root.roleSuggestions.length > 0
            width: parent.width
            spacing: 6
            Text { height: 26; verticalAlignment: Text.AlignVCenter; text: "Gợi ý:"; color: Theme.textMuted; font.pixelSize: 12 }
            Repeater {
                model: root.roleSuggestions
                delegate: Rectangle {
                    id: suggestion
                    required property string modelData
                    width: Math.min(suggestionText.implicitWidth + 22, parent.width)
                    height: 26
                    radius: 13
                    color: suggestionArea.containsMouse ? Theme.hoverFill : Theme.fieldFill
                    border.color: Theme.fieldBorder
                    Text {
                        id: suggestionText
                        anchors.fill: parent
                        anchors.leftMargin: 11
                        anchors.rightMargin: 11
                        verticalAlignment: Text.AlignVCenter
                        text: suggestion.modelData
                        color: Theme.textSoft
                        font.pixelSize: 12
                        elide: Text.ElideRight
                    }
                    MouseArea {
                        id: suggestionArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.addRole(suggestion.modelData)
                    }
                }
            }
        }
    }

    footer: [
        AppButton { text: "Hủy"; kind: "outline"; onClicked: root.close() },
        AppButton {
            objectName: "ctvSubmit"
            text: root.editing ? "Lưu thay đổi" : "Thêm CTV"
            icon: root.editing ? "check" : "user-plus"
            busy: Backend.busy
            enabled: !Backend.uploadingCover
            onClicked: root.submit()
        }
    ]
}
