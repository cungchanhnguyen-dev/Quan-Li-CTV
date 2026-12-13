import QtQuick
import SStudio

// Thẻ danh sách dùng chung cho các trang Thiết bị Studio: tiêu đề, ô tìm kiếm, chỗ đặt bộ lọc và bảng dữ liệu.
GlassPanel {
    id: root
    property string heading
    property string summary        // dòng chữ nhỏ cạnh tiêu đề, ví dụ "128 thiết bị · 12 đang mang đi"
    // Các dòng đã sẵn để hiển thị. Trường `search` (chữ thường) của mỗi dòng là nội dung dùng cho ô tìm kiếm.
    property var rows: []
    property alias columns: table.columns
    property alias searchText: search.text
    property string searchPlaceholder: "Tìm kiếm..."
    property string emptyTitle: "Chưa có dữ liệu"
    property string emptyIcon: "inbox"
    // Chỗ để nơi dùng đặt bộ lọc vào thanh công cụ, ngay bên trái ô tìm kiếm.
    property alias toolbar: toolbarRow.data
    signal rowClicked(var record)
    signal buttonClicked(var record, string key)

    radius: 20
    onRowsChanged: refresh(true)

    // keepScroll: dữ liệu vừa nạp lại thì giữ nguyên chỗ đang xem; đổi từ khóa tìm kiếm thì về đầu danh sách.
    function refresh(keepScroll) {
        const typed = search.text.trim().toLowerCase()
        const y = table.contentY
        table.model = typed === "" ? rows : rows.filter(r => (r.search || "").indexOf(typed) >= 0)
        if (keepScroll && y > 0)
            Qt.callLater(() => table.contentY = Math.min(y, table.maxContentY))
    }

    Text {
        id: headingText
        x: 20
        y: 16
        text: root.heading
        color: Theme.text
        font.pixelSize: 20
        font.weight: Font.DemiBold
    }
    Text {
        anchors.left: headingText.right
        anchors.leftMargin: 14
        anchors.right: toolbarRow.left
        anchors.rightMargin: 14
        anchors.baseline: headingText.baseline
        text: root.summary
        color: Theme.textMuted
        font.pixelSize: 13
        elide: Text.ElideRight
    }

    AppTextField {
        id: search
        objectName: "listSearch"
        anchors.right: parent.right
        anchors.rightMargin: 14
        y: 12
        width: Math.min(234, root.width * 0.3)
        fieldHeight: 38
        icon: "search"
        placeholder: root.searchPlaceholder
        onTextChanged: root.refresh(false)
    }
    Row {
        id: toolbarRow
        anchors.right: search.left
        anchors.rightMargin: 14
        y: 12
        height: 38
        spacing: 10
    }

    DataTable {
        id: table
        objectName: "listTable"
        dense: true
        x: 19
        y: 61
        width: parent.width - 33
        height: parent.height - y - 8
        emptyTitle: root.rows.length > 0 ? "Không tìm thấy dòng nào phù hợp" : root.emptyTitle
        emptyIcon: root.rows.length > 0 ? "search" : root.emptyIcon
        onRowClicked: record => root.rowClicked(record)
        onButtonClicked: (record, key) => root.buttonClicked(record, key)
    }
}
