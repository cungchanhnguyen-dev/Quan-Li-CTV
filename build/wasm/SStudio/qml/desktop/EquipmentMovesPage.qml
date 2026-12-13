import QtQuick
import SStudio

// Trang "Phiếu xuất – nhập": nhật ký bàn giao. Mỗi lần xuất, trả, chuyển kho, đưa sửa là một dòng mới; phiếu đã lập
// không sửa / xóa được (máy chủ chặn), chỉ tích được "xác nhận bàn giao". Phiếu tự cập nhật số đang mang đi, trạng thái,
// vị trí lưu và tình trạng của thiết bị trong danh mục tài sản.
Item {
    id: page
    property var shell
    readonly property string title: "Phiếu xuất – nhập"
    readonly property string subtitle: "Mỗi lần xuất, trả, chuyển kho hay đưa sửa là một dòng mới; phiếu đã lập không sửa đè được."
    readonly property string actionText: "Lập phiếu"
    function triggerAction() {
        const now = new Date()
        form.extraText = ""
        form.openWith("", { kind: "out", _date: Equipment.dayText(now), _time: Equipment.clockText(now), quantity: 1,
                            condition_out: "good", confirmed: false })
    }

    property string kindFilter

    readonly property var rows: {
        const out = [], list = Backend.equipmentMoves
        const assets = Equipment.assetsById, events = Equipment.eventsById
        for (let i = 0; i < list.length; ++i) {
            const m = list[i]
            if (kindFilter !== "" && m.kind !== kindFilter)
                continue
            const asset = assets[m.asset_id] || ({}), event = events[m.event_id] || ({})
            const condition = m.kind === "return" ? m.condition_in : m.condition_out
            out.push({
                id: m.id, code: m.code, timeText: Equipment.shortDateTimeText(m.happened_at),
                kindTag: Equipment.tag(Equipment.moveKinds, m.kind), eventCode: event.code || "",
                assetText: asset.code === undefined ? "" : asset.code + " · " + asset.name, quantity: m.quantity,
                giver: m.giver || "", receiver: m.receiver || "",
                conditionText: condition ? Equipment.option(Equipment.conditions, condition).label : "",
                missingText: m.missing_quantity > 0 ? m.missing_quantity : "",
                confirmTag: m.confirmed ? { text: "Đã xác nhận", tone: "green" } : { text: "Chưa", tone: "grey" },
                search: [m.code, event.code, event.name, asset.code, asset.name, m.giver, m.receiver, m.checker, m.notes]
                        .join(" ").toLowerCase()
            })
        }
        return out
    }

    function view(id) {
        const m = Backend.equipmentMoves.find(row => row.id === id)
        if (!m)
            return
        const when = Equipment.parseTime(m.happened_at)
        form.extraText = m.confirmed ? "" : "Xác nhận bàn giao"
        form.openWith(m.id, Object.assign({}, m, { _date: when ? Equipment.dayText(when) : "", _time: when ? Equipment.clockText(when) : "" }), true)
    }
    function save(v) {
        const day = /^(\d{4})-(\d{2})-(\d{2})$/.exec(v._date), clock = /^(\d{1,2}):(\d{2})$/.exec(v._time)
        if (!clock || Number(clock[1]) > 23 || Number(clock[2]) > 59) {
            form.errorText = "Giờ chưa đúng dạng HH:mm."
            return
        }
        v.happened_at = new Date(Number(day[1]), Number(day[2]) - 1, Number(day[3]), Number(clock[1]), Number(clock[2])).toISOString()
        delete v._date
        delete v._time
        v.confirmed = v.confirmed === "true"
        // Phiếu luôn là dòng mới: bỏ các ô để trống để máy chủ dùng giá trị mặc định.
        for (const key in v) {
            if (v[key] === "")
                delete v[key]
        }
        Backend.saveEquipment("equipment_moves", "", v, "Đã lập phiếu " + Equipment.option(Equipment.moveKinds, v.kind).label.toLowerCase() + ".")
    }

    ListPanel {
        x: -4
        width: parent.width + 9
        height: parent.height
        heading: "Phiếu"
        summary: Backend.equipmentMoves.length + " dòng"
        rows: page.rows
        searchPlaceholder: "Tìm mã phiếu, thiết bị, người..."
        emptyTitle: Backend.equipmentMoves.length > 0 ? "Không có phiếu nào khớp bộ lọc" : "Chưa có phiếu nào. Bấm \"Lập phiếu\" để ghi lần bàn giao đầu tiên."
        emptyIcon: "list-checks"
        toolbar: [
            SelectField {
                objectName: "moveKindFilter"
                width: 170
                fieldHeight: 38
                options: Equipment.moveKinds.map(k => k.label)
                emptyOptionText: "Tất cả loại"
                value: page.kindFilter === "" ? "" : Equipment.option(Equipment.moveKinds, page.kindFilter).label
                onActivated: v => page.kindFilter = v === "" ? "" : Equipment.moveKinds[options.indexOf(v)].value
            }
        ]
        columns: [
            { title: "Mã phiếu", key: "code", flex: 1.75, type: "strong" },
            { title: "Ngày giờ", key: "timeText", flex: 1.65 },
            { title: "Loại", key: "kindTag", flex: 1.2, type: "tag" },
            { title: "Sự kiện", key: "eventCode", flex: 1.2 },
            { title: "Mã tài sản · tên thiết bị", key: "assetText", flex: 2.2 },
            { title: "SL", key: "quantity", flex: 0.5, type: "number" },
            { title: "Người giao", key: "giver", flex: 1.1 },
            { title: "Người nhận / giữ", key: "receiver", flex: 1.3 },
            { title: "Tình trạng", key: "conditionText", flex: 1.15 },
            { title: "Thiếu/hỏng", key: "missingText", flex: 0.95, type: "number" },
            { title: "Bàn giao", key: "confirmTag", flex: 1.65, type: "tag" }
        ]
        onRowClicked: record => page.view(record.id)
    }

    RecordFormDialog {
        id: form
        objectName: "moveForm"
        title: recordId !== "" ? "Phiếu " + (values.code || "") : "Lập phiếu xuất – nhập"
        subtitle: recordId !== "" ? "Phiếu đã lập chỉ để xem; muốn điều chỉnh hãy lập một phiếu mới."
                                  : "Phiếu trả: số lượng là số đã kiểm nhận (kể cả thiếu / hỏng); thiết bị về kho theo tình trạng lúc nhận lại."
        columns: 3
        submitText: "Lập phiếu"
        fields: [
            { key: "kind", label: "Loại giao dịch", type: "select", required: true, options: Equipment.moveKinds },
            { key: "_date", label: "Ngày", type: "date", required: true },
            { key: "_time", label: "Giờ", required: true, placeholder: "HH:mm", icon: "clock", maxLength: 5 },
            { key: "asset_id", label: "Thiết bị (mã tài sản · tên)", type: "pick", required: true, span: 2,
              options: () => Equipment.assetOptions },
            { key: "quantity", label: "Số lượng", type: "number", required: true, maxLength: 6 },
            { key: "event_id", label: "Sự kiện", type: "pick", span: 2, placeholder: "Để trống nếu không gắn với sự kiện",
              options: () => Equipment.eventOptions },
            { key: "to_location", label: "Vị trí chuyển đến", required: true, show: v => v.kind === "transfer" },
            { key: "giver", label: "Người giao" },
            { key: "receiver", label: "Người nhận / người đang giữ" },
            { key: "checker", label: "Người kiểm nhận", show: v => v.kind === "return" },
            { key: "condition_out", label: "Tình trạng lúc xuất", type: "select", options: Equipment.conditions,
              show: v => v.kind !== "return" },
            { key: "accessories_out", label: "Phụ kiện lúc xuất", span: 2, maxLength: 500, show: v => v.kind !== "return" },
            { key: "condition_in", label: "Tình trạng lúc nhận lại", type: "select", options: Equipment.conditions,
              show: v => v.kind === "return" },
            { key: "missing_quantity", label: "Trong đó thiếu / hỏng", type: "number", maxLength: 6, show: v => v.kind === "return" },
            { key: "confirmed", label: "Xác nhận bàn giao", type: "select", options: Equipment.yesNoConfirmed },
            { key: "notes", label: "Ghi chú, hướng xử lý nếu hỏng / mất", span: 3, maxLength: 500 }
        ]
        onSubmitted: v => page.save(v)
        onExtraRequested: Backend.saveEquipment("equipment_moves", recordId, { confirmed: true }, "Đã xác nhận bàn giao.")
    }
}
