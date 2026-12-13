import QtQuick
import SStudio

// Trang "Công việc": nhu cầu nhân sự theo từng vị trí của các giải sắp diễn ra; thêm, sửa, xóa vị trí tại đây.
Item {
    id: page
    property var shell
    readonly property string title: "Công việc"
    readonly property string subtitle: "Vị trí công việc của các giải sắp diễn ra và số CTV còn thiếu."
    readonly property string actionText: "Thêm vị trí"
    function triggerAction() { positionForm.openFor(null) }

    function confirmDelete(record) {
        // Chép giá trị ra trước: `record` là dòng của bảng, có thể đổi khi dữ liệu tải lại trong lúc hộp xác nhận đang mở.
        const eventId = record.eventId, position = record.position
        const invited = record.accepted + record.pending + record.declined
        shell.confirm("Xóa vị trí",
                      "Xóa vị trí \"" + position + "\" khỏi giải \"" + record.eventName + "\"?"
                      + (invited > 0 ? " " + invited + " lời mời đã gửi cho vị trí này cũng bị thu hồi, CTV không nhận thông báo." : ""),
                      "Xóa vị trí", () => Backend.deletePosition(eventId, position))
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
            model: Backend.jobs
            emptyTitle: "Chưa có vị trí công việc nào cho các giải sắp diễn ra"
            emptyIcon: "clipboard-check"
            columns: [
                { title: "Vị trí", key: "position", flex: 1.8, type: "strong" },
                { title: "Giải", key: "eventName", flex: 2.2 },
                { title: "Ngày", key: "dateText", flex: 1.9 },
                { title: "Cần", key: "quantity", flex: 0.7, type: "number" },
                { title: "Đồng ý", key: "accepted", flex: 0.8, type: "number" },
                { title: "Chờ", key: "pending", flex: 0.7, type: "number" },
                { title: "Còn thiếu", key: "missing", flex: 1.1, type: "number" },
                { title: "", key: "invite", flex: 1.3, type: "button", buttonText: "Mời CTV", buttonIcon: "send" },
                { title: "", key: "edit", flex: 0.9, type: "button", buttonText: "Sửa", buttonIcon: "pencil" },
                { title: "", key: "delete", flex: 0.9, type: "button", buttonText: "Xóa", buttonIcon: "trash", buttonKind: "danger" }
            ]
            onRowClicked: record => page.shell.openEventDetail(record.eventId)
            onButtonClicked: (record, key) => {
                if (key === "edit")
                    positionForm.openFor(record)
                else if (key === "delete")
                    page.confirmDelete(record)
                else
                    page.shell.openInvite(record.eventId, "")
            }
        }
    }

    PositionFormDialog { id: positionForm; objectName: "positionForm" }
}
