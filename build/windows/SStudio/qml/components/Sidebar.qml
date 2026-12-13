import QtQuick
import SStudio

// Thanh điều hướng bên trái của bản quản lý. Mục đang chọn là viên trắng nổi, chữ và icon xanh.
Item {
    id: root
    property string current: "ctv"
    property bool online: true
    signal navigate(string key)

    // `section` khác rỗng: hiện tiêu đề nhóm phía trên mục đó.
    readonly property var items: [
        { key: "overview", text: "Tổng quan", icon: "house" },
        { key: "schedule", text: "Lịch giải", icon: "calendar", section: "ĐIỀU PHỐI" },
        { key: "ctv", text: "Quản lý CTV", icon: "users" },
        { key: "events", text: "Sự kiện", icon: "layers" },
        { key: "jobs", text: "Công việc", icon: "clipboard-check" },
        { key: "assets", text: "Danh mục tài sản", icon: "monitor", section: "THIẾT BỊ STUDIO" },
        { key: "equipmentEvents", text: "Sự kiện thiết bị", icon: "calendar-check" },
        { key: "equipmentMoves", text: "Phiếu xuất – nhập", icon: "list-checks" },
        { key: "equipmentChecks", text: "Kiểm kê – bảo trì", icon: "wrench" },
        { key: "reports", text: "Báo cáo", icon: "chart-column", section: "KHÁC" },
        { key: "settings", text: "Cài đặt", icon: "settings" }
    ]

    implicitWidth: 206

    Logo {
        x: 18
        y: 24
        markHeight: 36
        fontSize: 19
        subtitle: "Quản lý cộng tác viên"
    }

    Column {
        x: 10
        y: 88
        width: parent.width - 20

        Repeater {
            model: root.items
            delegate: Column {
                id: entry
                required property var modelData
                readonly property bool selected: root.current === modelData.key
                width: parent.width

                Item {
                    visible: (entry.modelData.section || "") !== ""
                    width: parent.width
                    height: 34
                    Text {
                        x: 14
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 7
                        text: entry.modelData.section || ""
                        color: Theme.textMuted
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                        font.letterSpacing: 0.8
                    }
                }
                Item {
                    width: parent.width
                    height: 44

                    GlassPanel {
                        anchors.fill: parent
                        anchors.topMargin: 2
                        anchors.bottomMargin: 2
                        radius: 10
                        visible: entry.selected
                    }
                    Rectangle {
                        anchors.fill: parent
                        anchors.topMargin: 2
                        anchors.bottomMargin: 2
                        radius: 10
                        visible: !entry.selected && entryArea.containsMouse
                        color: Theme.glassFill
                        opacity: 0.6
                    }
                    Icon {
                        x: 14
                        anchors.verticalCenter: parent.verticalCenter
                        name: entry.modelData.icon
                        size: 20
                        color: entry.selected ? Theme.primary : Theme.textSoft
                    }
                    Text {
                        x: 46
                        anchors.verticalCenter: parent.verticalCenter
                        text: entry.modelData.text
                        color: entry.selected ? Theme.primary : Theme.text
                        font.pixelSize: 15
                        font.weight: entry.selected ? Font.DemiBold : Font.Medium
                    }
                    MouseArea {
                        id: entryArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.navigate(entry.modelData.key)
                    }
                }
            }
        }
    }

    Row {
        x: 24
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 22
        spacing: 8
        Rectangle {
            width: 8
            height: 8
            radius: 4
            color: root.online ? Theme.green : Theme.amber
            anchors.verticalCenter: parent.verticalCenter
        }
        Text {
            text: root.online ? "Đồng bộ trực tiếp" : "Đang kết nối lại..."
            color: Theme.textMuted
            font.pixelSize: 12
            anchors.verticalCenter: parent.verticalCenter
        }
    }
}
