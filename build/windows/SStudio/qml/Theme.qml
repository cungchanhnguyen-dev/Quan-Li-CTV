pragma Singleton
import QtQuick

// Bảng màu và hằng số giao diện (theme sáng: nền xanh nhạt, thẻ trắng, màu chủ đạo xanh dương).
QtObject {
    readonly property string fontFamily: "Lexend"
    readonly property string appName: "Studio"

    // Item gốc (đã thu phóng) để các hộp thoại / menu / danh sách thả xuống gắn vào. Main.qml gán khi khởi động.
    property Item overlay: null

    // Nền
    readonly property color bgDeep: "#f5f8fd"
    readonly property color bgMid: "#eef3fb"
    readonly property color windowFill: "#f5f8fd"
    readonly property color sidebarFill: "#edf2fa"

    // Thẻ và ô nhập
    readonly property color glassFill: "#ffffff"
    readonly property color glassFillLight: "#f5f8fd"
    readonly property color glassBorder: "#e3e9f3"
    readonly property color glassBorderBright: "#d0d9e8"
    readonly property color headerFill: "#f1f5fb"
    readonly property color fieldFill: "#ffffff"
    readonly property color fieldBorder: "#d0d9e8"
    readonly property color hoverFill: "#eef4ff"
    readonly property color divider: "#e9eef5"
    readonly property color scrollbar: "#c3cddd"
    readonly property color shadow: "#1c3d8f"
    readonly property color scrim: "#0f1d40"

    // Thương hiệu
    readonly property color primary: "#2f5fe8"
    readonly property color primaryBright: "#4c7dff"
    readonly property color primaryDeep: "#2248c4"
    readonly property color chipFill: "#e6eeff"
    readonly property color textOnPrimary: "#ffffff"

    // Chữ
    readonly property color text: "#101c3d"
    readonly property color textSoft: "#4b5874"
    readonly property color textMuted: "#8792a8"

    // Trạng thái: màu tô (icon, thanh, chấm) và màu chữ đậm hơn để đọc rõ trên nền sáng.
    readonly property color green: "#1fae5f"
    readonly property color red: "#ee4b5a"
    readonly property color amber: "#f59e0b"
    readonly property color blue: "#0ea5e9"
    readonly property color greenText: "#15803d"
    readonly property color redText: "#c62828"
    readonly property color amberText: "#a15c00"
    readonly property color greenBadge: "#dff7e8"
    readonly property color amberBadge: "#fff2d6"
    readonly property color redBadge: "#fde5e7"
    readonly property color greyBadge: "#eef1f6"

    function statusText(key) {
        switch (key) {
        case "accepted": return "Đã đồng ý"
        case "declined": return "Từ chối"
        case "pending": return "Chờ phản hồi"
        case "inactive": return "Ngưng hoạt động"
        case "cancelled": return "Giải đã hủy"
        case "expired": return "Quá hạn"
        case "past": return "Đã diễn ra"
        case "scheduled": return "Sắp diễn ra"
        default: return "Chưa mời"
        }
    }

    // Icon theo tên vị trí / chuyên môn.
    function roleIcon(role) {
        const r = (role || "").toLowerCase()
        if (r.indexOf("âm thanh") >= 0) return "headphones"
        if (r.indexOf("quay") >= 0 || r.indexOf("phim") >= 0) return "video"
        if (r.indexOf("sân khấu") >= 0) return "theater"
        if (r.indexOf("ánh sáng") >= 0) return "lightbulb"
        if (r.indexOf("mc") >= 0 || r.indexOf("bình luận") >= 0) return "mic"
        if (r.indexOf("trọng tài") >= 0) return "shield-check"
        if (r.indexOf("ảnh") >= 0) return "camera"
        if (r.indexOf("kỹ thuật") >= 0) return "wrench"
        return "briefcase"
    }

    function pad2(n) {
        return n < 10 ? "0" + n : "" + n
    }

    function percent(part, total) {
        return total > 0 ? (part * 100 / total).toFixed(1).replace(".", ",") + "%" : "0%"
    }
}
