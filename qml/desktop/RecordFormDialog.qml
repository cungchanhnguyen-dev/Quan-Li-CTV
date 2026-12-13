import QtQuick
import SStudio

// Hộp thoại nhập liệu dựng từ danh sách mô tả trường, dùng cho các bảng của nhóm Thiết bị Studio.
// fields: [{ key, label, type, required, span, options, placeholder, icon, maxLength, show }]
//   type: "text" (mặc định) | "number" (số nguyên) | "date" (dd.MM.yyyy)
//         | "select" (chọn một trong options: [{ value, label }])
//         | "combo"  (gõ tự do, options là mảng chuỗi gợi ý)
//         | "pick"   (chọn một bản ghi trong options: [{ value, label }], gõ để lọc)
//   options có thể là hàm trả về mảng: danh sách được tính lại khi dữ liệu đổi mà không dựng lại ô nhập.
//   span: số cột trường chiếm (mặc định 1, tối đa `columns`).
//   show: hàm (values) => bool để ẩn / hiện trường theo các giá trị đang nhập; trường đang ẩn không được gửi đi.
// Kết quả phát qua `submitted(values)`: ngày ở dạng yyyy-MM-dd, số là số, còn lại là chuỗi (rỗng = để trống).
// `fields` phải là danh sách cố định: gán lại sẽ dựng lại mọi ô và làm mất nội dung đang gõ.
ModalDialog {
    id: root
    property var fields: []
    property int columns: 2
    property var values: ({})
    property string recordId          // rỗng = thêm mới
    property bool readOnly: false
    property string submitText: "Lưu"
    property string deleteText        // khác rỗng: hiện nút xóa khi đang sửa
    property string extraText         // khác rỗng: hiện thêm một nút ở chân hộp thoại
    property int resetTick: 0
    signal submitted(var values)
    signal deleteRequested()
    signal extraRequested()

    function openWith(id, initial, viewOnly) {
        recordId = id || ""
        readOnly = !!viewOnly
        values = Object.assign({}, initial || {})
        ++resetTick
        open()
    }
    function setValue(key, value) {
        if (values[key] === value)
            return
        const next = Object.assign({}, values)
        next[key] = value
        values = next
    }
    function textOf(key) {
        const v = values[key]
        return v === undefined || v === null ? "" : String(v)
    }
    function optionsOf(field) {
        return typeof field.options === "function" ? field.options() : (field.options || [])
    }
    // Chữ ban đầu của một ô nhập khi mở hộp thoại.
    function initialText(field) {
        const v = textOf(field.key)
        if (field.type === "date")
            return /^\d{4}-\d{2}-\d{2}/.test(v) ? Equipment.dateText(v) : v
        if (field.type === "pick") {
            const chosen = optionsOf(field).find(o => o.value === v)
            return chosen ? chosen.label : ""
        }
        return v
    }
    function edited(field, text) {
        if (field.type !== "pick") {
            setValue(field.key, text)
            return
        }
        // Ô chọn bản ghi: chỉ nhận đúng một dòng trong danh sách; "?" = đang gõ dở, chưa khớp dòng nào.
        const typed = text.trim()
        const chosen = optionsOf(field).find(o => o.label === typed)
        setValue(field.key, chosen ? chosen.value : (typed === "" ? "" : "?"))
    }
    function submit() {
        errorText = ""
        const out = {}
        for (let i = 0; i < fields.length; ++i) {
            const f = fields[i]
            if (f.show && !f.show(values))
                continue
            let v = textOf(f.key).trim()
            if (f.type === "pick" && v === "?") {
                errorText = f.label + ": hãy chọn một dòng trong danh sách."
                return
            }
            if (f.required && v === "") {
                errorText = "Chưa nhập: " + f.label + "."
                return
            }
            if (v !== "" && f.type === "number") {
                const digits = v.replace(/[.,\s]/g, "")
                if (!/^\d+$/.test(digits)) {
                    errorText = f.label + " phải là số."
                    return
                }
                v = parseInt(digits)
            } else if (v !== "" && f.type === "date") {
                v = Equipment.isoDate(v)
                if (v === "") {
                    errorText = f.label + " chưa đúng dạng dd.MM.yyyy."
                    return
                }
            }
            out[f.key] = v
        }
        submitted(out)
    }

    dialogWidth: columns >= 3 ? 760 : 580

    Connections {
        target: Backend
        enabled: root.opened
        function onActionFinished(action, ok, message) {
            if (action !== "saveEquipment" && action !== "deleteEquipment")
                return
            if (ok)
                root.close()
            else
                root.errorText = message
        }
    }

    Flow {
        id: grid
        width: parent.width
        spacing: 12
        readonly property real unit: (width - spacing * (root.columns - 1)) / root.columns

        Repeater {
            model: root.fields
            delegate: Loader {
                id: slot
                required property var modelData
                readonly property int span: Math.min(modelData.span || 1, root.columns)
                readonly property string caption: modelData.label + (modelData.required && !root.readOnly ? " *" : "")
                visible: !modelData.show || modelData.show(root.values)
                width: grid.unit * span + grid.spacing * (span - 1)
                enabled: !root.readOnly
                sourceComponent: modelData.type === "select" ? selectField
                                 : modelData.type === "date" ? dateField
                                 : modelData.type === "combo" || modelData.type === "pick" ? comboField : textField

                Component {
                    id: textField
                    AppTextField {
                        id: input
                        objectName: "field_" + slot.modelData.key
                        label: slot.caption
                        placeholder: slot.modelData.placeholder || ""
                        icon: slot.modelData.icon || ""
                        maximumLength: slot.modelData.maxLength || 300
                        inputMethodHints: slot.modelData.type === "number" ? Qt.ImhDigitsOnly : Qt.ImhNone
                        onTextChanged: root.edited(slot.modelData, input.text)
                        Component.onCompleted: input.text = root.initialText(slot.modelData)
                        Connections {
                            target: root
                            function onResetTickChanged() { input.text = root.initialText(slot.modelData) }
                        }
                    }
                }
                Component {
                    id: dateField
                    DateField {
                        id: input
                        objectName: "field_" + slot.modelData.key
                        label: slot.caption
                        onTextChanged: root.edited(slot.modelData, input.text)
                        Component.onCompleted: input.text = root.initialText(slot.modelData)
                        Connections {
                            target: root
                            function onResetTickChanged() { input.text = root.initialText(slot.modelData) }
                        }
                    }
                }
                Component {
                    id: comboField
                    ComboField {
                        id: input
                        readonly property var choices: root.optionsOf(slot.modelData)
                        objectName: "field_" + slot.modelData.key
                        label: slot.caption
                        placeholder: slot.modelData.placeholder || (slot.modelData.type === "pick" ? "Gõ để tìm rồi chọn" : "")
                        icon: slot.modelData.icon || ""
                        maximumLength: slot.modelData.maxLength || 300
                        options: slot.modelData.type === "pick" ? choices.map(o => o.label) : choices
                        onTextChanged: root.edited(slot.modelData, input.text)
                        Component.onCompleted: input.text = root.initialText(slot.modelData)
                        Connections {
                            target: root
                            function onResetTickChanged() { input.text = root.initialText(slot.modelData) }
                        }
                    }
                }
                Component {
                    id: selectField
                    SelectField {
                        id: select
                        readonly property var choices: root.optionsOf(slot.modelData)
                        objectName: "field_" + slot.modelData.key
                        label: slot.caption
                        options: choices.map(o => o.label)
                        value: {
                            const current = root.textOf(slot.modelData.key)
                            const chosen = select.choices.find(o => o.value === current)
                            return chosen ? chosen.label : ""
                        }
                        onActivated: v => root.setValue(slot.modelData.key, select.choices[options.indexOf(v)].value)
                    }
                }
            }
        }
    }

    footer: [
        AppButton {
            objectName: "recordDelete"
            visible: root.deleteText !== "" && root.recordId !== "" && !root.readOnly
            text: root.deleteText
            icon: "trash"
            kind: "danger"
            onClicked: root.deleteRequested()
        },
        AppButton {
            objectName: "recordExtra"
            visible: root.extraText !== ""
            text: root.extraText
            icon: "check"
            kind: "outline"
            busy: Backend.busy
            onClicked: root.extraRequested()
        },
        AppButton { text: root.readOnly ? "Đóng" : "Hủy"; kind: "outline"; onClicked: root.close() },
        AppButton {
            objectName: "recordSubmit"
            visible: !root.readOnly
            text: root.submitText
            icon: "check"
            busy: Backend.busy
            onClicked: root.submit()
        }
    ]
}
