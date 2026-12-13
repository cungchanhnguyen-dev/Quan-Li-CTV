import QtQuick
import QtQuick.Controls.Basic
import SStudio

// Bảng "Danh sách CTV": tìm kiếm, lọc, và mỗi dòng gồm STT / CTV / vai trò / lịch giải / trạng thái.
GlassPanel {
    id: root
    // CtvFilterModel từ Backend.ctvs
    property var model
    property int totalCount: 0
    property bool filterActive: false
    property alias searchText: search.text
    signal addRequested()
    signal filterRequested(Item anchor)
    signal menuRequested(var row, Item anchor)
    signal rowClicked(var row)
    signal clearFiltersRequested()

    radius: 20

    // Vị trí cột theo tỉ lệ bề rộng dòng (đo từ ảnh tham chiếu).
    readonly property real colRole: 0.307
    readonly property real colDate: 0.55
    readonly property real colStatus: 0.772

    Text {
        id: heading
        x: 20
        y: 16
        text: "Danh sách CTV"
        color: Theme.text
        font.pixelSize: 20
        font.weight: Font.DemiBold
    }
    AppButton {
        anchors.left: heading.right
        anchors.leftMargin: 16
        anchors.verticalCenter: heading.verticalCenter
        objectName: "ctvAdd"
        text: "Thêm CTV"
        icon: "user-plus"
        kind: "outline"
        implicitHeight: 32
        fontSize: 13
        horizontalPadding: 12
        onClicked: root.addRequested()
    }

    IconButton {
        id: filterButton
        objectName: "ctvFilter"
        anchors.right: parent.right
        anchors.rightMargin: 14
        y: 12
        width: 39
        height: 38
        size: 38
        icon: "funnel"
        active: root.filterActive
        badge: root.filterActive
        onClicked: root.filterRequested(filterButton)
    }
    AppTextField {
        id: search
        objectName: "ctvSearch"
        anchors.right: filterButton.left
        anchors.rightMargin: 17
        y: 12
        width: Math.min(234, root.width * 0.3)
        fieldHeight: 38
        icon: "search"
        placeholder: "Tìm kiếm CTV..."
        onTextChanged: if (root.model) root.model.searchText = text
    }

    // Chỗ để nơi dùng đặt thêm điều khiển vào thanh công cụ, ngay bên trái ô tìm kiếm.
    property alias toolbar: toolbarRow.data
    Row {
        id: toolbarRow
        anchors.right: search.left
        anchors.rightMargin: 14
        y: 12
        height: 38
        spacing: 8
    }

    Rectangle {
        id: header
        x: 19
        y: 61
        width: parent.width - 33
        height: 36
        radius: 10
        color: Theme.headerFill

        component HeaderText: Text {
            anchors.verticalCenter: parent.verticalCenter
            color: Theme.textSoft
            font.pixelSize: 14
            font.weight: Font.Medium
        }
        HeaderText { x: 12; width: 32; horizontalAlignment: Text.AlignHCenter; text: "STT" }
        HeaderText { x: 56; text: "CTV" }
        HeaderText { x: header.width * root.colRole; text: "Vai trò" }
        HeaderText { x: header.width * root.colDate; text: "Lịch giải" }
        HeaderText { x: header.width * root.colStatus; text: "Trạng thái" }
    }

    ListView {
        id: list
        anchors.left: header.left
        anchors.right: header.right
        anchors.top: header.bottom
        anchors.topMargin: 1
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 8
        clip: true
        model: root.model
        boundsBehavior: Flickable.StopAtBounds
        // Thanh trượt nằm ở lề phải của bảng (ngoài danh sách) để đủ to mà không đè lên nút ba chấm.
        ScrollBar.vertical: ScrollBar {
            parent: list.parent
            anchors.top: list.top
            anchors.bottom: list.bottom
            anchors.left: list.right
            anchors.leftMargin: 2
            policy: list.contentHeight > list.height ? ScrollBar.AlwaysOn : ScrollBar.AlwaysOff
            width: 10
            minimumSize: 0.12
            contentItem: Rectangle { radius: 5; color: Theme.scrollbar; opacity: parent.pressed || parent.hovered ? 1 : 0.8 }
        }

        delegate: Item {
            id: rowItem
            required property int index
            required property var model
            width: list.width
            height: 50.5
            opacity: model.isActive ? 1 : 0.55

            Rectangle {
                anchors.fill: parent
                anchors.topMargin: 2
                anchors.bottomMargin: 2
                radius: 10
                color: Theme.hoverFill
                visible: hover.hovered
            }
            HoverHandler { id: hover }
            // Bấm vào dòng (trừ nút ba chấm nằm phía trên) để xem hồ sơ CTV.
            MouseArea {
                objectName: "ctvRow" + rowItem.index
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.rowClicked(rowItem.rowData())
            }

            // Số thứ tự trong danh sách đang hiển thị (đánh lại khi tìm kiếm / lọc).
            Text {
                x: 12
                width: 32
                anchors.verticalCenter: parent.verticalCenter
                horizontalAlignment: Text.AlignHCenter
                text: rowItem.index + 1
                color: Theme.textSoft
                font.pixelSize: 14
            }
            Avatar {
                x: 56
                anchors.verticalCenter: parent.verticalCenter
                size: 42
                name: rowItem.model.fullName
                source: rowItem.model.avatarUrl
            }
            Text {
                x: 111
                width: rowItem.width * root.colRole - 122
                anchors.verticalCenter: parent.verticalCenter
                text: rowItem.model.fullName
                color: Theme.text
                font.pixelSize: 16
                font.weight: Font.DemiBold
                elide: Text.ElideRight
            }

            InfoRow {
                x: rowItem.width * root.colRole - 2
                anchors.verticalCenter: parent.verticalCenter
                icon: Theme.roleIcon(rowItem.model.roleText)
                text: rowItem.model.roleText !== "" ? rowItem.model.roleText : "—"
                fontSize: 15
                spacing: 10
                iconColor: Theme.textSoft
                maxTextWidth: rowItem.width * (root.colDate - root.colRole) - 44
            }

            InfoRow {
                x: rowItem.width * root.colDate + 4
                anchors.verticalCenter: parent.verticalCenter
                icon: "calendar"
                text: rowItem.model.eventDateText !== "" ? rowItem.model.eventDateText : "—"
                color: Theme.text
                iconColor: Theme.textSoft
                spacing: 10
            }

            StatusBadge {
                x: rowItem.width * root.colStatus - 4
                anchors.verticalCenter: parent.verticalCenter
                statusKey: rowItem.model.statusKey
            }

            IconButton {
                id: kebab
                objectName: "rowMenu" + rowItem.index
                anchors.right: parent.right
                anchors.rightMargin: 2
                anchors.verticalCenter: parent.verticalCenter
                size: 32
                iconSize: 22
                framed: false
                icon: "ellipsis-vertical"
                onClicked: root.menuRequested(rowItem.rowData(), kebab)
            }

            function rowData() {
                const m = rowItem.model
                return {
                    id: m.id, fullName: m.fullName, email: m.email, hasLogin: m.hasLogin, phone: m.phone, specialty: m.specialty,
                    avatarUrl: m.avatarUrl,
                    isActive: m.isActive, invitationId: m.invitationId, inviteStatus: m.inviteStatus,
                    position: m.position, declineReason: m.declineReason
                }
            }

            Rectangle {
                visible: rowItem.index < list.count - 1
                x: 111
                width: parent.width - 111
                height: 1
                anchors.bottom: parent.bottom
                color: Theme.divider
                opacity: 0.8
            }
        }
    }

    StateView {
        anchors.fill: list
        visible: list.count === 0
        compact: true
        kind: "empty"
        icon: root.totalCount === 0 ? "users" : "search"
        title: root.totalCount === 0 ? "Chưa có CTV nào" : "Không tìm thấy CTV phù hợp"
        message: root.totalCount === 0 ? "Bấm \"Thêm CTV\" để tạo tài khoản cộng tác viên đầu tiên." : ""
        actionText: root.totalCount === 0 ? "" : "Xóa tìm kiếm và bộ lọc"
        onAction: root.clearFiltersRequested()
    }
}
