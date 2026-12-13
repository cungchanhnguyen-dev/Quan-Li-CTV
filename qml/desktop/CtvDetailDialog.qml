import QtQuick
import SStudio

// Hồ sơ đầy đủ của một CTV: liên hệ, giấy tờ, tài khoản ngân hàng và ảnh CCCD.
// Phần chi tiết là dữ liệu cá nhân nhạy cảm nên tải riêng mỗi lần mở (Backend.loadCtvDetail) và bỏ đi khi đóng.
ModalDialog {
    id: root
    property var row: ({})
    property var detail: ({})
    property string phase: "loading"    // "loading" | "error" | "ready"
    property string loadError
    // side -> đường link tạm tới ảnh, hoặc "failed"
    property var documents: ({})
    readonly property bool hasDetail: phase === "ready" && detail.idNumber !== undefined
    // Đang sửa: các ô thông tin thành ô nhập. Lưu qua Backend.saveCtv (liên hệ) rồi Backend.saveCtvDetail (hồ sơ chi tiết).
    property bool editing: false
    property bool detailPending: false

    function openFor(ctv) {
        row = ctv
        editing = false
        load()
        open()
    }
    function startEdit() {
        errorText = ""
        editName.text = row.fullName || ""
        editPhone.text = row.phone || ""
        editEmail.text = row.email || ""
        editRole.text = row.specialty || ""
        editEnglishName.text = detail.englishName || ""
        editIdNumber.text = detail.idNumber || ""
        editTaxCode.text = detail.taxCode || ""
        editIdIssueInfo.text = detail.idIssueInfo || ""
        editAddress.text = detail.address || ""
        editMailingAddress.text = detail.mailingAddress || ""
        editVendorLink.text = detail.vendorLink || ""
        editBankAccountName.text = detail.bankAccountName || ""
        editBankAccountNumber.text = detail.bankAccountNumber || ""
        editBankName.text = detail.bankName || ""
        editBankBranch.text = detail.bankBranch || ""
        editing = true
    }
    function detailForm() {
        return {
            englishName: editEnglishName.text.trim(), idNumber: editIdNumber.text.trim(), taxCode: editTaxCode.text.trim(),
            idIssueInfo: editIdIssueInfo.text.trim(), address: editAddress.text.trim(),
            mailingAddress: editMailingAddress.text.trim(), vendorLink: editVendorLink.text.trim(),
            bankAccountName: editBankAccountName.text.trim(), bankAccountNumber: editBankAccountNumber.text.trim(),
            bankName: editBankName.text.trim(), bankBranch: editBankBranch.text.trim()
        }
    }
    // Chỉ gửi phần có thay đổi: liên hệ trước, xong mới tới hồ sơ chi tiết (xem onActionFinished).
    function save() {
        errorText = ""
        const form = detailForm()
        detailPending = Object.keys(form).some(key => form[key] !== (detail[key] || ""))
        const contactChanged = editName.text.trim() !== (row.fullName || "") || editPhone.text.trim() !== (row.phone || "")
            || editEmail.text.trim().toLowerCase() !== (row.email || "") || editRole.text.trim() !== (row.specialty || "")
        if (contactChanged)
            Backend.saveCtv(row.id, { fullName: editName.text, email: editEmail.text, password: "",
                                      phone: editPhone.text, specialty: editRole.text })
        else if (detailPending)
            Backend.saveCtvDetail(row.id, form)
        else
            editing = false
    }
    function load() {
        detail = ({})
        documents = ({})
        loadError = ""
        phase = "loading"
        Backend.loadCtvDetail(row.id)
    }
    onClosed: {
        editing = false
        detail = ({})
        documents = ({})
        viewer.visible = false
    }

    title: row.fullName || "Cộng tác viên"
    subtitle: (detail.partnerType || "Cộng tác viên") + (row.isActive === false ? " · Ngưng hoạt động" : "")
    dialogWidth: 720

    Connections {
        target: Backend
        enabled: root.opened
        function onCtvDetailLoaded(id, ok, detail, error) {
            if (id !== root.row.id)
                return
            root.detail = detail
            root.loadError = error
            root.phase = ok ? "ready" : "error"
        }
        function onCtvDocumentReady(id, side, url) {
            if (id !== root.row.id)
                return
            const next = Object.assign({}, root.documents)
            next[side] = url !== "" ? url : "failed"
            root.documents = next
        }
        function onActionFinished(action, ok, message) {
            if (!root.editing || (action !== "saveCtv" && action !== "saveCtvDetail"))
                return
            if (!ok) {
                root.errorText = message
                return
            }
            if (action === "saveCtv" && root.detailPending) {
                Backend.saveCtvDetail(root.row.id, root.detailForm())
                return
            }
            if (action === "saveCtvDetail")
                root.detail = Object.assign({}, root.detail, root.detailForm())
            root.editing = false
        }
        // Họ tên, email, số điện thoại, vai trò nằm trong dữ liệu tải sẵn: lấy lại dòng mới nhất sau mỗi lần đồng bộ.
        function onDataChanged() {
            for (let i = 0; i < Backend.allCtvs.count; ++i) {
                const ctv = Backend.allCtvs.get(i)
                if (ctv.id === root.row.id) {
                    root.row = ctv
                    return
                }
            }
        }
    }

    component SectionTitle: Text {
        color: Theme.primary
        font.pixelSize: 13
        font.weight: Font.DemiBold
        font.capitalization: Font.AllUppercase
        font.letterSpacing: 0.4
    }
    // Một ô thông tin; đặt trong Flow. Giá trị bôi đen và sao chép được.
    component Field: Column {
        property string label
        property string value
        property bool wide: false
        width: wide ? parent.width : (parent.width - parent.spacing) / 2
        spacing: 2
        Text { text: parent.label; color: Theme.textMuted; font.pixelSize: 12 }
        TextEdit {
            width: parent.width
            text: parent.value !== "" ? parent.value : "—"
            readOnly: true
            selectByMouse: true
            wrapMode: TextEdit.Wrap
            color: Theme.text
            font.pixelSize: 15
            selectionColor: Theme.primary
            selectedTextColor: Theme.textOnPrimary
        }
    }

    // Ô nhập khi sửa; đặt trong Flow, cùng cách chia cột với Field.
    component EditField: AppTextField {
        property bool wide: false
        width: wide ? parent.width : (parent.width - parent.spacing) / 2
        maximumLength: 300
    }

    SectionTitle { text: "Liên hệ" }
    Flow {
        visible: !root.editing
        width: parent.width
        spacing: 14
        Field { objectName: "detailEmail"; label: "Email"; value: root.row.email || "" }
        Field { objectName: "detailLogin"; label: "Tài khoản đăng nhập"; value: root.row.hasLogin ? "Có (đăng nhập bằng email này)" : "Chưa có" }
        Field { label: "Số điện thoại"; value: root.row.phone || "" }
        Field { label: "Vai trò"; value: root.row.specialty || "" }
    }
    Flow {
        visible: root.editing
        width: parent.width
        spacing: 14
        EditField { id: editName; objectName: "editName"; label: "Họ và tên" }
        EditField { id: editPhone; objectName: "editPhone"; label: "Số điện thoại" }
        EditField { id: editEmail; objectName: "editEmail"; label: "Email" }
        EditField { id: editRole; objectName: "editRole"; label: "Vai trò (nhiều vai trò cách nhau bằng dấu phẩy)" }
    }

    StateView {
        width: parent.width
        height: 130
        visible: !root.editing && (root.phase !== "ready" || !root.hasDetail)
        compact: true
        kind: root.phase === "ready" ? "empty" : root.phase
        icon: root.phase === "ready" ? "info" : (root.phase === "error" ? "wifi-off" : "refresh-cw")
        title: root.phase === "ready" ? "Chưa có hồ sơ chi tiết" : (root.phase === "error" ? "Không tải được hồ sơ" : "Đang tải hồ sơ...")
        message: root.phase === "ready" ? "CTV này chưa được nhập thông tin CCCD, thuế và tài khoản ngân hàng." : root.loadError
        actionText: root.phase === "error" ? "Thử lại" : ""
        onAction: root.load()
    }

    SectionTitle { visible: root.hasDetail || root.editing; text: "Thông tin cá nhân" }
    Flow {
        visible: root.editing
        width: parent.width
        spacing: 14
        EditField { id: editEnglishName; objectName: "editEnglishName"; label: "Tên tiếng Anh" }
        EditField { id: editIdNumber; objectName: "editIdNumber"; label: "Số CCCD" }
        EditField { id: editTaxCode; objectName: "editTaxCode"; label: "Mã số thuế" }
        EditField { id: editIdIssueInfo; objectName: "editIdIssueInfo"; label: "Ngày cấp / nơi cấp CCCD" }
        EditField { id: editAddress; objectName: "editAddress"; wide: true; label: "Địa chỉ" }
        EditField { id: editMailingAddress; objectName: "editMailingAddress"; wide: true; label: "Địa chỉ nhận thư" }
        EditField { id: editVendorLink; objectName: "editVendorLink"; wide: true; label: "Link Gigi" }
    }
    Flow {
        visible: root.hasDetail && !root.editing
        width: parent.width
        spacing: 14
        Field { label: "Họ và tên"; value: root.row.fullName || "" }
        Field { label: "Tên tiếng Anh"; value: root.detail.englishName || "" }
        Field { objectName: "detailIdNumber"; label: "Số CCCD"; value: root.detail.idNumber || "" }
        Field { label: "Mã số thuế"; value: root.detail.taxCode || "" }
        Field { visible: value !== ""; wide: true; label: "Ngày cấp / nơi cấp CCCD"; value: root.detail.idIssueInfo || "" }
        Field { wide: true; label: "Địa chỉ"; value: root.detail.address || "" }
        Field { wide: true; label: "Địa chỉ nhận thư"; value: root.detail.mailingAddress || "" }
        Field { wide: true; label: "Link Gigi"; value: root.detail.vendorLink || "" }
    }

    SectionTitle { visible: root.hasDetail || root.editing; text: "Tài khoản ngân hàng" }
    Flow {
        visible: root.editing
        width: parent.width
        spacing: 14
        EditField { id: editBankAccountName; objectName: "editBankAccountName"; label: "Tên tài khoản" }
        EditField { id: editBankAccountNumber; objectName: "editBankAccountNumber"; label: "Số tài khoản" }
        EditField { id: editBankName; objectName: "editBankName"; label: "Ngân hàng" }
        EditField { id: editBankBranch; objectName: "editBankBranch"; label: "Chi nhánh" }
    }
    Flow {
        visible: root.hasDetail && !root.editing
        width: parent.width
        spacing: 14
        Field { label: "Tên tài khoản"; value: root.detail.bankAccountName || "" }
        Field { objectName: "detailBankNumber"; label: "Số tài khoản"; value: root.detail.bankAccountNumber || "" }
        Field { label: "Ngân hàng"; value: root.detail.bankName || "" }
        Field { label: "Chi nhánh"; value: root.detail.bankBranch || "" }
    }

    SectionTitle { visible: root.hasDetail; text: "Ảnh CCCD" }
    Row {
        id: photos
        visible: root.hasDetail
        width: parent.width
        spacing: 14
        Repeater {
            model: [{ side: "front", label: "Mặt trước" }, { side: "back", label: "Mặt sau" }]
            delegate: Column {
                id: slot
                required property var modelData
                // "" = đang xin link, "failed" = không lấy được, còn lại là đường link tạm
                readonly property string link: root.documents[modelData.side] || ""
                readonly property bool expected: modelData.side === "front" ? !!root.detail.hasFront : !!root.detail.hasBack
                width: (photos.width - photos.spacing) / 2
                spacing: 5
                Text { text: slot.modelData.label; color: Theme.textMuted; font.pixelSize: 12 }
                Rectangle {
                    width: parent.width
                    height: Math.round(width * 0.63)
                    radius: 12
                    color: Theme.glassFillLight
                    border.color: Theme.glassBorder
                    Image {
                        id: photo
                        objectName: "detailPhoto-" + slot.modelData.side
                        anchors.fill: parent
                        anchors.margins: 4
                        source: slot.link !== "" && slot.link !== "failed" ? slot.link : ""
                        fillMode: Image.PreserveAspectFit
                        asynchronous: true
                        cache: false
                    }
                    Text {
                        anchors.centerIn: parent
                        visible: photo.status !== Image.Ready
                        text: !slot.expected ? "Chưa có ảnh"
                              : (slot.link === "failed" || photo.status === Image.Error ? "Không tải được ảnh" : "Đang tải ảnh...")
                        color: Theme.textMuted
                        font.pixelSize: 13
                    }
                    MouseArea {
                        anchors.fill: parent
                        enabled: photo.status === Image.Ready
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            viewer.source = slot.link
                            viewer.visible = true
                        }
                    }
                }
            }
        }
    }
    Text {
        visible: root.hasDetail
        text: "Bấm vào ảnh để xem lớn."
        color: Theme.textMuted
        font.pixelSize: 12
    }

    // Xem ảnh lớn; bấm bất kỳ đâu để đóng.
    Item {
        id: viewer
        objectName: "detailViewer"
        property alias source: large.source
        parent: Theme.overlay
        anchors.fill: parent
        z: 300
        visible: false
        onVisibleChanged: if (!visible) source = ""
        Rectangle { anchors.fill: parent; color: Theme.scrim; opacity: 0.85 }
        Image {
            id: large
            anchors.fill: parent
            anchors.margins: 28
            fillMode: Image.PreserveAspectFit
            asynchronous: true
            cache: false
        }
        MouseArea {
            anchors.fill: parent
            onClicked: viewer.visible = false
            onWheel: wheel => wheel.accepted = true
        }
    }

    footer: [
        AppButton { objectName: "detailClose"; visible: !root.editing; text: "Đóng"; kind: "outline"; onClicked: root.close() },
        AppButton {
            objectName: "detailEdit"
            visible: !root.editing && root.phase === "ready"
            text: "Sửa thông tin"
            icon: "pencil"
            onClicked: root.startEdit()
        },
        AppButton {
            objectName: "detailCancel"
            visible: root.editing
            text: "Hủy"
            kind: "outline"
            onClicked: { root.errorText = ""; root.editing = false }
        },
        AppButton {
            objectName: "detailSave"
            visible: root.editing
            text: "Lưu thay đổi"
            icon: "check"
            busy: Backend.busy
            onClicked: root.save()
        }
    ]
}
