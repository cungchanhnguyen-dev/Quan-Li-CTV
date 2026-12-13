import QtQuick
import SStudio

// Thêm một vị trí công việc vào giải, hoặc sửa tên / số lượng của vị trí đang có (trang Công việc).
ModalDialog {
    id: root
    property string eventId
    property string oldName             // rỗng = thêm mới
    property string eventLabel          // khi sửa: tên giải chứa vị trí (không đổi được)
    readonly property bool editing: oldName !== ""
    // Các giải sắp diễn ra để chọn khi thêm vị trí: [{ id, label }]
    property var eventChoices: []

    // record: một dòng của bảng Công việc, hoặc null để thêm vị trí mới.
    function openFor(record) {
        const list = []
        for (let i = 0; i < Backend.events.count; ++i) {
            const e = Backend.events.get(i)
            if (!e.cancelled && !e.isPast)
                list.push({ id: e.id, label: e.name + " · " + e.dateText })
        }
        eventChoices = list
        oldName = record ? record.position : ""
        eventLabel = record ? record.eventName + " · " + record.dateText : ""
        eventId = record ? record.eventId : (list.length === 1 ? list[0].id : "")
        name.text = record ? record.position : ""
        quantity.text = record ? String(record.quantity) : "1"
        open()
        name.field.forceActiveFocus()
    }
    function submit() {
        errorText = ""
        Backend.savePosition(eventId, oldName, name.text, parseInt(quantity.text) || 0)
    }

    title: editing ? "Sửa vị trí" : "Thêm vị trí"
    subtitle: editing ? "Đổi tên vị trí thì các lời mời đã gửi cho vị trí này cũng đổi theo." : ""
    dialogWidth: 440

    Connections {
        target: Backend
        enabled: root.opened
        function onActionFinished(action, ok, message) {
            if (action !== "savePosition")
                return
            if (ok)
                root.close()
            else
                root.errorText = message
        }
    }

    AppTextField {
        visible: root.editing
        width: parent.width
        label: "Giải"
        text: root.eventLabel
        icon: "calendar"
        readOnly: true
    }
    SelectField {
        id: eventSelect
        objectName: "positionEvent"
        visible: !root.editing
        width: parent.width
        label: "Giải"
        placeholder: root.eventChoices.length > 0 ? "Chọn giải" : "Chưa có giải sắp diễn ra"
        options: root.eventChoices.map(c => c.label)
        value: {
            const chosen = root.eventChoices.find(c => c.id === root.eventId)
            return chosen ? chosen.label : ""
        }
        onActivated: v => root.eventId = root.eventChoices[options.indexOf(v)].id
    }
    ComboField {
        id: name
        objectName: "positionName"
        width: parent.width
        label: "Tên vị trí"
        options: Backend.specialties
        placeholder: "Chọn hoặc gõ tên vị trí"
        icon: "briefcase"
        maximumLength: 60
        onAccepted: root.submit()
    }
    AppTextField {
        id: quantity
        objectName: "positionQuantity"
        width: parent.width
        label: "Số CTV cần"
        placeholder: "1"
        icon: "users"
        maximumLength: 3
        inputMethodHints: Qt.ImhDigitsOnly
        onAccepted: root.submit()
    }

    footer: [
        AppButton { text: "Hủy"; kind: "outline"; onClicked: root.close() },
        AppButton {
            objectName: "positionSubmit"
            text: root.editing ? "Lưu thay đổi" : "Thêm vị trí"
            icon: root.editing ? "check" : "plus"
            busy: Backend.busy
            onClicked: root.submit()
        }
    ]
}
