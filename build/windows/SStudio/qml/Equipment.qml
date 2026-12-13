pragma Singleton
import QtQuick
import SStudio

// Hằng số, tra cứu và hàm định dạng dùng chung cho nhóm trang "Thiết bị Studio".
// Dữ liệu lấy từ Backend.assets / equipmentEvents / equipmentReservations (tên trường = tên cột trong bảng).
QtObject {
    readonly property var categories: ["Camera", "Âm thanh", "Ánh sáng", "Mạng", "Máy tính", "Phụ kiện"]
    readonly property var units: ["Cái", "Bộ", "Cuộn", "Chiếc", "Hộp"]
    readonly property var departments: ["AOV", "Free Fire"]

    // Mỗi lựa chọn: value lưu trong bảng, label hiển thị, tone là màu của nhãn trong bảng.
    readonly property var conditions: [
        { value: "good", label: "Tốt", tone: "green" },
        { value: "check", label: "Cần kiểm tra", tone: "amber" },
        { value: "broken", label: "Hỏng", tone: "red" },
        { value: "disposed", label: "Thanh lý", tone: "grey" }
    ]
    readonly property var statuses: [
        { value: "in_stock", label: "Trong kho", tone: "green" },
        { value: "reserved", label: "Đã giữ cho sự kiện", tone: "blue" },
        { value: "out", label: "Đang mang đi", tone: "amber" },
        { value: "repair", label: "Đang sửa", tone: "amber" },
        { value: "lost", label: "Thất lạc", tone: "red" }
    ]
    readonly property var moveKinds: [
        { value: "out", label: "Xuất", tone: "blue" },
        { value: "return", label: "Trả", tone: "green" },
        { value: "transfer", label: "Chuyển kho", tone: "grey" },
        { value: "repair", label: "Đưa sửa", tone: "amber" }
    ]
    readonly property var prepStatuses: [
        { value: "new", label: "Mới tạo", tone: "grey" },
        { value: "preparing", label: "Đang chuẩn bị", tone: "amber" },
        { value: "ready", label: "Đã sẵn sàng", tone: "blue" },
        { value: "out", label: "Đã xuất kho", tone: "amber" },
        { value: "returned", label: "Đã trả đủ", tone: "green" },
        { value: "cancelled", label: "Đã hủy", tone: "red" }
    ]
    readonly property var yesNoLost: [{ value: "false", label: "Bình thường" }, { value: "true", label: "Thất lạc" }]
    readonly property var yesNoConfirmed: [{ value: "false", label: "Chưa xác nhận" }, { value: "true", label: "Đã xác nhận" }]

    function option(list, value) {
        return list.find(o => o.value === value) || { value: value, label: value || "", tone: "grey" }
    }
    function tag(list, value) {
        const o = option(list, value)
        return { text: o.label, tone: o.tone }
    }

    // --- Tra cứu ---
    function indexById(rows) {
        const map = {}
        for (let i = 0; i < rows.length; ++i)
            map[rows[i].id] = rows[i]
        return map
    }
    readonly property var assetsById: indexById(Backend.assets)
    readonly property var eventsById: indexById(Backend.equipmentEvents)
    readonly property var assetOptions: Backend.assets.map(a => ({ value: a.id, label: a.code + " · " + a.name }))
    readonly property var eventOptions: Backend.equipmentEvents.map(e => ({ value: e.id, label: e.code + " · " + e.name }))

    // id thiết bị -> { code, depart_date } của sự kiện sớm nhất đang giữ thiết bị đó
    // (bỏ qua sự kiện đã trả đủ, đã hủy hoặc đã qua ngày về).
    readonly property var holds: {
        const events = eventsById, map = {}, today = todayIso()
        const list = Backend.equipmentReservations
        for (let i = 0; i < list.length; ++i) {
            const e = events[list[i].event_id]
            if (!e || e.prep_status === "returned" || e.prep_status === "cancelled" || e.return_date < today)
                continue
            const current = map[list[i].asset_id]
            if (!current || e.depart_date < current.depart_date)
                map[list[i].asset_id] = { code: e.code, depart_date: e.depart_date }
        }
        return map
    }
    // Trạng thái hiển thị của một thiết bị: thất lạc > đang sửa / đang mang đi (theo phiếu) > đã giữ > trong kho.
    function assetStatusKey(asset) {
        if (asset.is_lost)
            return "lost"
        if (asset.out_quantity > 0)
            return asset.status === "repair" ? "repair" : "out"
        return holds[asset.id] ? "reserved" : "in_stock"
    }
    // Các giá trị đang có của một cột (để gợi ý khi nhập), đứng sau các giá trị gợi ý sẵn trong `base`.
    function suggestions(rows, key, base) {
        const out = (base || []).slice()
        const extra = []
        for (let i = 0; i < rows.length; ++i) {
            const v = (rows[i][key] || "").trim()
            if (v !== "" && out.indexOf(v) < 0 && extra.indexOf(v) < 0)
                extra.push(v)
        }
        extra.sort((a, b) => a.localeCompare(b))
        return out.concat(extra)
    }

    // --- Ngày giờ và số ---
    function todayIso() {
        const d = new Date()
        return d.getFullYear() + "-" + Theme.pad2(d.getMonth() + 1) + "-" + Theme.pad2(d.getDate())
    }
    function dayText(d) {
        return Theme.pad2(d.getDate()) + "." + Theme.pad2(d.getMonth() + 1) + "." + d.getFullYear()
    }
    function clockText(d) {
        return Theme.pad2(d.getHours()) + ":" + Theme.pad2(d.getMinutes())
    }
    // "2026-12-09" -> "09.12.2026"
    function dateText(iso) {
        const m = /^(\d{4})-(\d{2})-(\d{2})/.exec(iso || "")
        return m ? m[3] + "." + m[2] + "." + m[1] : ""
    }
    // "09.12.2026" -> "2026-12-09"; chuỗi rỗng nếu không phải một ngày có thật
    function isoDate(text) {
        const m = /^(\d{1,2})\.(\d{1,2})\.(\d{4})$/.exec((text || "").trim())
        if (!m)
            return ""
        const d = new Date(Number(m[3]), Number(m[2]) - 1, Number(m[1]))
        if (d.getMonth() !== Number(m[2]) - 1)
            return ""
        return m[3] + "-" + Theme.pad2(Number(m[2])) + "-" + Theme.pad2(Number(m[1]))
    }
    // Mốc thời gian của máy chủ ("2026-12-09T13:07:04.498597+07:00") -> Date theo giờ máy đang dùng; null nếu sai dạng.
    function parseTime(iso) {
        const m = /^(\d{4})-(\d{2})-(\d{2})[T ](\d{2}):(\d{2})(?::(\d{2}))?(?:\.\d+)?(Z|[+-]\d{2}(?::?\d{2})?)?$/.exec(iso || "")
        if (!m)
            return null
        let ms = Date.UTC(Number(m[1]), Number(m[2]) - 1, Number(m[3]), Number(m[4]), Number(m[5]), Number(m[6] || 0))
        const zone = m[7] || "Z"
        if (zone !== "Z") {
            const digits = zone.replace(":", "")
            const minutes = Number(digits.substring(1, 3)) * 60 + Number(digits.substring(3, 5) || 0)
            ms -= (digits[0] === "-" ? -1 : 1) * minutes * 60000
        }
        return new Date(ms)
    }
    function dateTimeText(iso) {
        const d = parseTime(iso)
        return d ? dayText(d) + " " + clockText(d) : ""
    }
    // Dạng gọn cho bảng nhiều cột: "09.12.26 18:45"
    function shortDateTimeText(iso) {
        const d = parseTime(iso)
        return d ? Theme.pad2(d.getDate()) + "." + Theme.pad2(d.getMonth() + 1) + "." + Theme.pad2(d.getFullYear() % 100) + " " + clockText(d) : ""
    }
    // 12500000 -> "12.500.000"
    function money(value) {
        if (value === null || value === undefined || value === "")
            return ""
        return String(Math.round(Number(value))).replace(/\B(?=(\d{3})+(?!\d))/g, ".")
    }
}
