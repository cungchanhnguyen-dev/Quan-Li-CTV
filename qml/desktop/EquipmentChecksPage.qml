import QtQuick
import SStudio

// Trang "Kiểm kê – bảo trì": mỗi lần kiểm kê hoặc sửa chữa một thiết bị là một dòng.
// Lần kiểm kê mới nhất cập nhật "tình trạng" của thiết bị trong danh mục tài sản (máy chủ làm việc này khi thêm dòng).
Item {
    id: page
    property var shell
    readonly property string title: "Kiểm kê – bảo trì"
    readonly property string subtitle: "Ghi lại mỗi lần kiểm kê, sửa chữa và ngày cần kiểm tra tiếp theo của từng thiết bị."
    readonly property string actionText: "Thêm lần kiểm"
    function triggerAction() { form.openWith("", { checked_on: Equipment.todayIso(), actual_condition: "good" }) }

    property string conditionFilter

    readonly property var rows: {
        const out = [], list = Backend.equipmentChecks, assets = Equipment.assetsById, today = Equipment.todayIso()
        for (let i = 0; i < list.length; ++i) {
            const c = list[i]
            if (conditionFilter !== "" && c.actual_condition !== conditionFilter)
                continue
            const asset = assets[c.asset_id] || ({})
            out.push({
                id: c.id, dateText: Equipment.dateText(c.checked_on), assetCode: asset.code || "", assetName: asset.name || "",
                checker: c.checker || "", conditionTag: Equipment.tag(Equipment.conditions, c.actual_condition),
                discrepancy: c.discrepancy || "", repair_content: c.repair_content || "", costText: Equipment.money(c.repair_cost),
                // Đã tới hoặc quá ngày kiểm tra tiếp theo thì tô vàng để dễ thấy.
                nextTag: c.next_check_on ? { text: Equipment.dateText(c.next_check_on), tone: c.next_check_on <= today ? "amber" : "grey" }
                                         : { text: "", tone: "grey" },
                search: [asset.code, asset.name, c.checker, c.discrepancy, c.repair_content, c.notes].join(" ").toLowerCase()
            })
        }
        return out
    }

    ListPanel {
        x: -4
        width: parent.width + 9
        height: parent.height
        heading: "Kiểm kê – bảo trì"
        summary: Backend.equipmentChecks.length + " dòng"
        rows: page.rows
        searchPlaceholder: "Tìm thiết bị, người kiểm..."
        emptyTitle: Backend.equipmentChecks.length > 0 ? "Không có dòng nào khớp bộ lọc" : "Chưa có lần kiểm kê nào. Bấm \"Thêm lần kiểm\" để bắt đầu."
        emptyIcon: "wrench"
        toolbar: [
            SelectField {
                objectName: "checkConditionFilter"
                width: 190
                fieldHeight: 38
                options: Equipment.conditions.map(c => c.label)
                emptyOptionText: "Tất cả tình trạng"
                value: page.conditionFilter === "" ? "" : Equipment.option(Equipment.conditions, page.conditionFilter).label
                onActivated: v => page.conditionFilter = v === "" ? "" : Equipment.conditions[options.indexOf(v)].value
            }
        ]
        columns: [
            { title: "Ngày kiểm kê", key: "dateText", flex: 1.1 },
            { title: "Mã tài sản", key: "assetCode", flex: 1.1, type: "strong" },
            { title: "Tên thiết bị", key: "assetName", flex: 1.7 },
            { title: "Người kiểm", key: "checker", flex: 1.1 },
            { title: "Tình trạng thực tế", key: "conditionTag", flex: 1.45, type: "tag" },
            { title: "Chênh lệch", key: "discrepancy", flex: 1.4 },
            { title: "Nội dung sửa chữa", key: "repair_content", flex: 1.7 },
            { title: "Chi phí sửa", key: "costText", flex: 1 },
            { title: "Kiểm tra tiếp theo", key: "nextTag", flex: 1.45, type: "tag" }
        ]
        onRowClicked: record => form.openWith(record.id, Backend.equipmentChecks.find(row => row.id === record.id))
    }

    RecordFormDialog {
        id: form
        objectName: "checkForm"
        title: recordId !== "" ? "Sửa lần kiểm kê" : "Thêm lần kiểm kê – bảo trì"
        submitText: recordId !== "" ? "Lưu thay đổi" : "Thêm"
        deleteText: "Xóa"
        fields: [
            { key: "checked_on", label: "Ngày kiểm kê", type: "date", required: true },
            { key: "asset_id", label: "Thiết bị (mã tài sản · tên)", type: "pick", required: true, options: () => Equipment.assetOptions },
            { key: "checker", label: "Người kiểm" },
            { key: "actual_condition", label: "Tình trạng thực tế", type: "select", required: true, options: Equipment.conditions },
            { key: "discrepancy", label: "Chênh lệch so với sổ", span: 2, maxLength: 500, placeholder: "Ví dụ: thiếu 1 pin, sai vị trí lưu" },
            { key: "repair_content", label: "Nội dung sửa chữa", span: 2, maxLength: 500 },
            { key: "repair_cost", label: "Chi phí sửa (VND)", type: "number", maxLength: 15 },
            { key: "next_check_on", label: "Ngày kiểm tra tiếp theo", type: "date" },
            { key: "notes", label: "Ghi chú", span: 2, maxLength: 500 }
        ]
        onSubmitted: v => Backend.saveEquipment("equipment_checks", recordId, v, recordId !== "" ? "Đã lưu lần kiểm kê." : "Đã thêm lần kiểm kê.")
        onDeleteRequested: {
            const id = recordId
            page.shell.confirm("Xóa dòng kiểm kê", "Xóa hẳn dòng kiểm kê – bảo trì này? Tình trạng của thiết bị trong danh mục giữ nguyên.",
                               "Xóa", () => Backend.deleteEquipment("equipment_checks", id, "Đã xóa dòng kiểm kê."))
        }
    }
}
