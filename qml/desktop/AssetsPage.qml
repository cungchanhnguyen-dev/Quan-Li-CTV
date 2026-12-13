import QtQuick
import SStudio

// Trang "Danh mục tài sản": mỗi thiết bị có serial một dòng (số lượng 1); thiết bị không serial quản lý theo số lượng.
// Số đang mang đi và trạng thái trong kho / đang mang đi / đang sửa do phiếu xuất – nhập tự cập nhật.
Item {
    id: page
    property var shell
    readonly property string title: "Danh mục tài sản"
    readonly property string subtitle: "Mỗi thiết bị có serial một dòng. Số đang mang đi và trạng thái tự tính từ phiếu xuất – nhập."
    readonly property string actionText: "Thêm thiết bị"
    function triggerAction() {
        form.subtitle = ""
        form.openWith("", { unit: "Cái", quantity: 1, condition: "good", is_lost: false })
    }

    property string categoryFilter
    property string statusFilter

    readonly property var rows: {
        const out = [], list = Backend.assets
        for (let i = 0; i < list.length; ++i) {
            const a = list[i]
            const statusKey = Equipment.assetStatusKey(a)
            if ((categoryFilter !== "" && (a.category || "") !== categoryFilter) || (statusFilter !== "" && statusKey !== statusFilter))
                continue
            out.push({
                id: a.id, code: a.code, name: a.name, category: a.category || "", brand_model: a.brand_model || "",
                serial: a.serial || "", quantityText: a.quantity + " " + (a.unit || ""), outText: a.out_quantity > 0 ? a.out_quantity : "",
                location: a.location || "", department: a.department || "", keeper: a.keeper || "",
                conditionTag: Equipment.tag(Equipment.conditions, a.condition),
                statusTag: statusKey === "reserved" ? { text: "Giữ " + Equipment.holds[a.id].code, tone: "blue" }
                                                    : Equipment.tag(Equipment.statuses, statusKey),
                search: [a.code, a.name, a.category, a.brand_model, a.serial, a.location, a.department, a.keeper, a.notes]
                        .join(" ").toLowerCase()
            })
        }
        return out
    }
    readonly property string summary: {
        const list = Backend.assets
        let out = 0, repair = 0, lost = 0
        for (let i = 0; i < list.length; ++i) {
            const key = Equipment.assetStatusKey(list[i])
            out += key === "out" ? 1 : 0
            repair += key === "repair" ? 1 : 0
            lost += key === "lost" ? 1 : 0
        }
        return list.length + " dòng · " + out + " đang mang đi · " + repair + " đang sửa" + (lost > 0 ? " · " + lost + " thất lạc" : "")
    }

    function edit(id) {
        const a = Equipment.assetsById[id]
        if (!a)
            return
        form.subtitle = "Trạng thái: " + Equipment.option(Equipment.statuses, Equipment.assetStatusKey(a)).label
                        + " · Đang mang đi: " + a.out_quantity + "/" + a.quantity
        form.openWith(a.id, a)
    }

    ListPanel {
        id: panel
        x: -4
        width: parent.width + 9
        height: parent.height
        heading: "Tài sản"
        summary: page.summary
        rows: page.rows
        searchPlaceholder: "Tìm mã, tên, serial..."
        emptyTitle: Backend.assets.length > 0 ? "Không có thiết bị nào khớp bộ lọc" : "Chưa có thiết bị nào. Bấm \"Thêm thiết bị\" để bắt đầu."
        emptyIcon: "monitor"
        toolbar: [
            SelectField {
                objectName: "assetCategoryFilter"
                width: 170
                fieldHeight: 38
                options: Equipment.suggestions(Backend.assets, "category", [])
                emptyOptionText: "Tất cả nhóm"
                value: page.categoryFilter
                onActivated: v => page.categoryFilter = v
            },
            SelectField {
                objectName: "assetStatusFilter"
                width: 190
                fieldHeight: 38
                options: Equipment.statuses.map(s => s.label)
                emptyOptionText: "Tất cả trạng thái"
                value: page.statusFilter === "" ? "" : Equipment.option(Equipment.statuses, page.statusFilter).label
                onActivated: v => page.statusFilter = v === "" ? "" : Equipment.statuses[options.indexOf(v)].value
            }
        ]
        columns: [
            { title: "Mã tài sản", key: "code", flex: 1.2, type: "strong" },
            { title: "Tên thiết bị", key: "name", flex: 1.6 },
            { title: "Nhóm", key: "category", flex: 0.9 },
            { title: "Hãng / Model", key: "brand_model", flex: 1.2 },
            { title: "Serial", key: "serial", flex: 1.2 },
            { title: "SL", key: "quantityText", flex: 0.8 },
            { title: "Đang đi", key: "outText", flex: 0.95, type: "number" },
            { title: "Vị trí lưu", key: "location", flex: 1.1 },
            { title: "Bộ phận", key: "department", flex: 1 },
            { title: "Phụ trách", key: "keeper", flex: 1.05 },
            { title: "Tình trạng", key: "conditionTag", flex: 1.5, type: "tag" },
            { title: "Trạng thái", key: "statusTag", flex: 2.05, type: "tag" }
        ]
        onRowClicked: record => page.edit(record.id)
    }

    RecordFormDialog {
        id: form
        objectName: "assetForm"
        title: recordId !== "" ? "Sửa thiết bị" : "Thêm thiết bị"
        columns: 3
        submitText: recordId !== "" ? "Lưu thay đổi" : "Thêm thiết bị"
        deleteText: "Xóa"
        fields: [
            { key: "code", label: "Mã tài sản", required: true, placeholder: "Ví dụ: CAM-001", maxLength: 30 },
            { key: "name", label: "Tên thiết bị", required: true, span: 2, placeholder: "Ví dụ: Camera PXW" },
            { key: "category", label: "Nhóm tài sản", type: "combo",
              options: () => Equipment.suggestions(Backend.assets, "category", Equipment.categories) },
            { key: "brand_model", label: "Hãng / Model" },
            { key: "serial", label: "Serial", placeholder: "Để trống nếu không có" },
            { key: "unit", label: "Đơn vị tính", type: "combo", required: true, maxLength: 20,
              options: () => Equipment.suggestions(Backend.assets, "unit", Equipment.units) },
            { key: "quantity", label: "Số lượng", type: "number", required: true, maxLength: 6 },
            { key: "location", label: "Vị trí lưu", type: "combo", placeholder: "Kho, tủ, phòng...",
              options: () => Equipment.suggestions(Backend.assets, "location", []) },
            { key: "department", label: "Bộ phận quản lý", type: "combo",
              options: () => Equipment.suggestions(Backend.assets, "department", Equipment.departments) },
            { key: "keeper", label: "Người phụ trách", type: "combo",
              options: () => Equipment.suggestions(Backend.assets, "keeper", []) },
            { key: "condition", label: "Tình trạng", type: "select", options: Equipment.conditions },
            { key: "purchase_date", label: "Ngày mua", type: "date" },
            { key: "purchase_value", label: "Giá trị (VND)", type: "number", maxLength: 15 },
            { key: "is_lost", label: "Thất lạc", type: "select", options: Equipment.yesNoLost },
            { key: "notes", label: "Phụ kiện đi kèm / ghi chú", span: 3, maxLength: 500, placeholder: "Pin, sạc, dây, chân đế..." }
        ]
        onSubmitted: v => {
            v.is_lost = v.is_lost === "true"
            Backend.saveEquipment("assets", recordId, v, recordId !== "" ? "Đã lưu thiết bị." : "Đã thêm thiết bị.")
        }
        onDeleteRequested: {
            const id = recordId, code = values.code
            page.shell.confirm("Xóa thiết bị",
                               "Xóa hẳn thiết bị " + code + " khỏi danh mục, kèm lịch sử kiểm kê của nó? Thiết bị đã có phiếu xuất – nhập "
                               + "thì không xóa được: hãy đổi tình trạng sang \"Thanh lý\".",
                               "Xóa", () => Backend.deleteEquipment("assets", id, "Đã xóa thiết bị " + code + "."))
        }
    }
}
