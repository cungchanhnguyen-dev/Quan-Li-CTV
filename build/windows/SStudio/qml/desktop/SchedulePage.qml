import QtQuick
import SStudio

// Trang "Lịch giải": toàn bộ giải theo thời gian, kèm tình hình nhân sự.
Item {
    id: page
    property var shell
    readonly property string title: "Lịch giải"
    readonly property string subtitle: "Lịch thi đấu và tình hình xác nhận nhân sự của từng giải."
    readonly property string actionText: "Tạo lịch giải"
    function triggerAction() { shell.openEventForm("") }

    // Thêm cột hiển thị được tính từ dữ liệu thật của Backend.events.
    readonly property var rows: {
        Backend.revision
        const out = []
        for (let i = 0; i < Backend.events.count; ++i) {
            const e = Backend.events.get(i)
            out.push({
                id: e.id, dateText: e.dateText, timeText: e.timeText, name: e.name, venue: e.venue,
                staffing: e.accepted + "/" + e.needed + " (chờ " + e.pending + ")",
                state: e.cancelled ? "cancelled" : (e.isPast ? "past" : "scheduled")
            })
        }
        return out
    }

    GlassPanel {
        x: -4
        width: parent.width + 9
        height: parent.height
        radius: 20

        DataTable {
            x: 19
            y: 18
            width: parent.width - 33
            height: parent.height - 28
            model: page.rows
            emptyTitle: "Chưa có lịch giải nào"
            emptyIcon: "calendar"
            columns: [
                { title: "Ngày", key: "dateText", flex: 2.1, type: "strong" }, // đủ chỗ cho giải nhiều ngày: "10.03 – 02.04.2028"
                { title: "Giờ", key: "timeText", flex: 1.2 },
                { title: "Tên giải", key: "name", flex: 2.3, type: "strong" },
                { title: "Địa điểm", key: "venue", flex: 1.6 },
                { title: "Đồng ý / Cần", key: "staffing", flex: 1.3 },
                { title: "Trạng thái", key: "state", flex: 1.5, type: "badge" },
                { title: "", key: "delete", flex: 0.9, type: "button", buttonText: "Xóa", buttonIcon: "trash", buttonKind: "danger" }
            ]
            onRowClicked: record => page.shell.openEventDetail(record.id)
            onButtonClicked: record => page.shell.confirmDeleteEvent(record.id, record.name)
        }
    }
}
