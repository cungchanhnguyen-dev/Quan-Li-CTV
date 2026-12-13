import QtQuick
import SStudio

// Trang "Sự kiện thiết bị": mỗi sự kiện một mã (EVT-<năm>-<số>); cho biết thiết bị nào đang được giữ cho sự kiện nào,
// kể cả trước ngày xuất kho.
Item {
    id: page
    property var shell
    readonly property string title: "Sự kiện thiết bị"
    readonly property string subtitle: "Mỗi sự kiện một mã riêng. Bấm \"Thiết bị\" để giữ trước thiết bị cho sự kiện."
    readonly property string actionText: "Tạo sự kiện"
    function triggerAction() { form.openWith("", { prep_status: "new" }) }

    property string statusFilter

    readonly property var rows: {
        const held = {}
        const reservations = Backend.equipmentReservations
        for (let i = 0; i < reservations.length; ++i)
            held[reservations[i].event_id] = (held[reservations[i].event_id] || 0) + reservations[i].quantity
        const out = [], list = Backend.equipmentEvents
        for (let i = 0; i < list.length; ++i) {
            const e = list[i]
            if (statusFilter !== "" && e.prep_status !== statusFilter)
                continue
            out.push({
                id: e.id, code: e.code, name: e.name, location: e.location || "",
                departText: Equipment.dateText(e.depart_date), returnText: Equipment.dateText(e.return_date),
                requester: e.requester || "", approver: e.approver || "", equipment_lead: e.equipment_lead || "",
                heldText: held[e.id] || "", statusTag: Equipment.tag(Equipment.prepStatuses, e.prep_status),
                search: [e.code, e.name, e.location, e.requester, e.approver, e.equipment_lead, e.notes].join(" ").toLowerCase()
            })
        }
        return out
    }

    ListPanel {
        x: -4
        width: parent.width + 9
        height: parent.height
        heading: "Sự kiện"
        summary: Backend.equipmentEvents.length + " sự kiện"
        rows: page.rows
        searchPlaceholder: "Tìm mã, tên sự kiện..."
        emptyTitle: Backend.equipmentEvents.length > 0 ? "Không có sự kiện nào khớp bộ lọc" : "Chưa có sự kiện nào. Bấm \"Tạo sự kiện\" để bắt đầu."
        emptyIcon: "calendar-check"
        toolbar: [
            SelectField {
                objectName: "equipmentEventStatusFilter"
                width: 190
                fieldHeight: 38
                options: Equipment.prepStatuses.map(s => s.label)
                emptyOptionText: "Tất cả trạng thái"
                value: page.statusFilter === "" ? "" : Equipment.option(Equipment.prepStatuses, page.statusFilter).label
                onActivated: v => page.statusFilter = v === "" ? "" : Equipment.prepStatuses[options.indexOf(v)].value
            }
        ]
        columns: [
            { title: "Mã sự kiện", key: "code", flex: 1.55, type: "strong" },
            { title: "Tên giải / sự kiện", key: "name", flex: 1.85 },
            { title: "Địa điểm", key: "location", flex: 1.3 },
            { title: "Ngày đi", key: "departText", flex: 1.25 },
            { title: "Ngày về dự kiến", key: "returnText", flex: 1.4 },
            { title: "Người yêu cầu", key: "requester", flex: 1.2 },
            { title: "Người duyệt", key: "approver", flex: 1.1 },
            { title: "Phụ trách TB", key: "equipment_lead", flex: 1.15 },
            { title: "Đã giữ", key: "heldText", flex: 0.7, type: "number" },
            { title: "Chuẩn bị", key: "statusTag", flex: 1.6, type: "tag" },
            { title: "", key: "hold", flex: 1.55, type: "button", buttonText: "Thiết bị", buttonIcon: "monitor" }
        ]
        onRowClicked: record => form.openWith(record.id, Equipment.eventsById[record.id])
        onButtonClicked: (record, key) => holdDialog.openFor(record.id)
    }

    RecordFormDialog {
        id: form
        objectName: "equipmentEventForm"
        title: recordId !== "" ? "Sửa sự kiện" : "Tạo sự kiện"
        submitText: recordId !== "" ? "Lưu thay đổi" : "Tạo sự kiện"
        deleteText: "Xóa"
        fields: [
            { key: "name", label: "Tên giải / sự kiện", required: true, span: 2 },
            { key: "code", label: "Mã sự kiện", placeholder: "Để trống: tự sinh EVT-năm-số", maxLength: 30 },
            { key: "location", label: "Địa điểm", icon: "map-pin" },
            { key: "depart_date", label: "Ngày đi", type: "date", required: true },
            { key: "return_date", label: "Ngày về dự kiến", type: "date", required: true },
            { key: "requester", label: "Người yêu cầu" },
            { key: "approver", label: "Người duyệt" },
            { key: "equipment_lead", label: "Người phụ trách thiết bị" },
            { key: "prep_status", label: "Trạng thái chuẩn bị", type: "select", options: Equipment.prepStatuses },
            { key: "notes", label: "Ghi chú", span: 2, maxLength: 500 }
        ]
        onSubmitted: v => Backend.saveEquipment("equipment_events", recordId, v, recordId !== "" ? "Đã lưu sự kiện." : "Đã tạo sự kiện.")
        onDeleteRequested: {
            const id = recordId, code = values.code
            page.shell.confirm("Xóa sự kiện",
                               "Xóa hẳn sự kiện " + code + " cùng danh sách thiết bị đang giữ cho nó? Sự kiện đã có phiếu xuất – nhập "
                               + "thì không xóa được: hãy đổi trạng thái sang \"Đã hủy\" hoặc \"Đã trả đủ\".",
                               "Xóa", () => Backend.deleteEquipment("equipment_events", id, "Đã xóa sự kiện " + code + "."))
        }
    }

    EquipmentHoldDialog { id: holdDialog; objectName: "equipmentHoldDialog" }
}
