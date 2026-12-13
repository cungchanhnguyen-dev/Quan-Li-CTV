import QtQuick
import SStudio

// Trang "Báo cáo": tỉ lệ phản hồi theo giải và mức độ tham gia theo CTV (tính từ dữ liệu thật).
Item {
    id: page
    property var shell
    readonly property string title: "Báo cáo"
    readonly property string subtitle: "Tỉ lệ phản hồi theo giải và mức độ tham gia của từng cộng tác viên."
    readonly property string actionText: ""
    function triggerAction() {}

    readonly property var eventRows: {
        Backend.revision
        const out = []
        for (let i = 0; i < Backend.events.count; ++i) {
            const e = Backend.events.get(i)
            out.push({
                id: e.id, name: e.name, dateText: e.dateText, invited: e.invited, accepted: e.accepted,
                declined: e.declined, pending: e.pending, rate: Theme.percent(e.accepted, e.invited),
                state: e.cancelled ? "cancelled" : (e.isPast ? "past" : "scheduled")
            })
        }
        return out
    }

    GlassPanel {
        id: byEvent
        x: -4
        width: parent.width + 9
        height: (parent.height - 16) * 0.5
        radius: 20

        Text { x: 20; y: 14; text: "Phản hồi theo giải"; color: Theme.text; font.pixelSize: 19; font.weight: Font.DemiBold }
        DataTable {
            x: 19
            y: 50
            width: parent.width - 33
            height: parent.height - 60
            rowHeight: 42
            model: page.eventRows
            emptyTitle: "Chưa có giải đấu"
            columns: [
                { title: "Giải", key: "name", flex: 2.5, type: "strong" },
                { title: "Ngày", key: "dateText", flex: 1.5 },
                { title: "Đã mời", key: "invited", flex: 0.8, type: "number" },
                { title: "Đồng ý", key: "accepted", flex: 0.8, type: "number" },
                { title: "Từ chối", key: "declined", flex: 0.8, type: "number" },
                { title: "Chờ", key: "pending", flex: 0.7, type: "number" },
                { title: "Tỉ lệ đồng ý", key: "rate", flex: 1, type: "number" },
                { title: "Trạng thái", key: "state", flex: 1.4, type: "badge" }
            ]
            onRowClicked: record => page.shell.openEventDetail(record.id)
        }
    }

    GlassPanel {
        x: -4
        anchors.top: byEvent.bottom
        anchors.topMargin: 16
        anchors.bottom: parent.bottom
        width: parent.width + 9
        radius: 20

        Text { x: 20; y: 14; text: "Tham gia theo CTV"; color: Theme.text; font.pixelSize: 19; font.weight: Font.DemiBold }
        DataTable {
            x: 19
            y: 50
            width: parent.width - 33
            height: parent.height - 60
            rowHeight: 42
            model: Backend.allCtvs
            emptyTitle: "Chưa có CTV"
            emptyIcon: "users"
            columns: [
                { title: "CTV", key: "fullName", flex: 2.4, type: "strong" },
                { title: "Chuyên môn", key: "specialty", flex: 2 },
                { title: "Lời mời", key: "totalInvited", flex: 0.8, type: "number" },
                { title: "Đồng ý", key: "totalAccepted", flex: 0.8, type: "number" },
                { title: "Từ chối", key: "totalDeclined", flex: 0.8, type: "number" },
                { title: "Chờ", key: "totalPending", flex: 0.7, type: "number" }
            ]
        }
    }
}
