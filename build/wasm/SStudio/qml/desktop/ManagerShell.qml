import QtQuick
import SStudio

// Khung ứng dụng quản lý: thanh điều hướng, phần đầu trang và trang hiện tại.
Item {
    id: shell
    property string page: "ctv"

    // --- API cho các trang ---
    function openCtvForm(row) { ctvForm.openFor(row) }
    function openCtvDetail(row) { ctvDetail.openFor(row) }
    function openEventForm(eventId) { eventForm.openFor(eventId) }
    function openInvite(eventId, preselectCtvId) { inviteDialog.openFor(eventId, preselectCtvId) }
    function openEventDetail(eventId) { eventDetail.openFor(eventId) }
    function confirm(title, message, confirmLabel, callback) { confirmDialog.ask(title, message, confirmLabel, callback) }
    function confirmDeleteEvent(eventId, name) {
        confirm("Xóa giải đấu",
                "Xóa hẳn giải \"" + name + "\" cùng toàn bộ lời mời của giải? Không khôi phục được, và CTV đã được mời sẽ KHÔNG "
                + "nhận thông báo. Nếu muốn báo cho CTV, hãy dùng \"Hủy giải\".",
                "Xóa vĩnh viễn", () => Backend.deleteEvent(eventId))
    }

    readonly property var pages: ({
        "overview": "OverviewPage.qml",
        "schedule": "SchedulePage.qml",
        "ctv": "CtvManagePage.qml",
        "events": "EventsPage.qml",
        "jobs": "JobsPage.qml",
        "assets": "AssetsPage.qml",
        "equipmentEvents": "EquipmentEventsPage.qml",
        "equipmentMoves": "EquipmentMovesPage.qml",
        "equipmentChecks": "EquipmentChecksPage.qml",
        "reports": "ReportsPage.qml",
        "settings": "SettingsPage.qml"
    })

    Item {
        id: frame
        anchors.fill: parent

        // Nền sidebar và vạch ngăn với phần nội dung
        Rectangle { width: sidebar.width; height: parent.height; color: Theme.sidebarFill }
        Rectangle { x: sidebar.width; width: 1; height: parent.height; color: Theme.glassBorder }

        Sidebar {
            id: sidebar
            objectName: "sidebar"
            height: parent.height
            current: shell.page
            online: Backend.realtimeConnected
            onNavigate: key => shell.page = key
        }

        Item {
            id: contentArea
            anchors.left: sidebar.right
            anchors.leftMargin: 28
            anchors.right: parent.right
            anchors.rightMargin: 26
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 18

            PageHeader {
                id: header
                width: parent.width
                title: pageLoader.item ? pageLoader.item.title : ""
                subtitle: pageLoader.item ? pageLoader.item.subtitle : ""
                actionText: pageLoader.item ? pageLoader.item.actionText : ""
                onAction: pageLoader.item.triggerAction()
                onBellClicked: anchor => notificationPopover.openAt(anchor)
                onAccountClicked: anchor => accountMenu.openAt(anchor)
            }

            // Băng báo lỗi mạng khi đã có dữ liệu cũ
            Rectangle {
                id: offlineBanner
                visible: Backend.loaded && Backend.loadError !== ""
                anchors.top: header.bottom
                anchors.topMargin: -6
                width: parent.width
                height: visible ? 38 : 0
                radius: 10
                color: Theme.amberBadge
                border.color: "#f3d28a"
                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    x: 12
                    spacing: 10
                    Icon { name: "wifi-off"; size: 18; color: Theme.amberText; anchors.verticalCenter: parent.verticalCenter }
                    Text {
                        text: Backend.loadError + " Dữ liệu đang hiển thị có thể chưa mới nhất."
                        color: Theme.amberText
                        font.pixelSize: 13
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }
                AppButton {
                    anchors.right: parent.right
                    anchors.rightMargin: 5
                    anchors.verticalCenter: parent.verticalCenter
                    implicitHeight: 28
                    fontSize: 12
                    kind: "outline"
                    text: "Thử lại"
                    busy: Backend.refreshing
                    onClicked: Backend.refreshAll()
                }
            }

            Loader {
                id: pageLoader
                anchors.top: offlineBanner.visible ? offlineBanner.bottom : header.bottom
                anchors.topMargin: offlineBanner.visible ? 8 : 0
                anchors.bottom: parent.bottom
                width: parent.width
                source: shell.pages[shell.page]
                onLoaded: item.shell = shell
            }

            // Che nội dung khi chưa tải được lần đầu
            Rectangle {
                anchors.fill: pageLoader
                anchors.margins: -6
                radius: 16
                color: Theme.windowFill
                visible: !Backend.loaded && shell.page !== "settings"
                MouseArea { anchors.fill: parent; hoverEnabled: true }
                StateView {
                    anchors.fill: parent
                    kind: Backend.loadError !== "" ? "error" : "loading"
                    title: Backend.loadError !== "" ? "Không tải được dữ liệu" : "Đang tải dữ liệu..."
                    message: Backend.loadError
                    actionText: Backend.loadError !== "" ? "Thử lại" : ""
                    onAction: Backend.refreshAll()
                }
            }
        }
    }

    // --- Thông báo ---
    Item {
        id: notificationPopover
        parent: Theme.overlay
        anchors.fill: parent
        z: 250
        visible: false
        property real px: 0
        property real py: 0
        function openAt(anchor) {
            const p = anchor.mapToItem(Theme.overlay, 0, anchor.height + 8)
            px = Math.max(8, Math.min(p.x + anchor.width - 380, Theme.overlay.width - 388))
            py = p.y
            visible = true
        }
        MouseArea { anchors.fill: parent; onClicked: notificationPopover.visible = false; onWheel: wheel => wheel.accepted = true }
        GlassPanel {
            x: notificationPopover.px
            y: notificationPopover.py
            width: 380
            height: Math.min(460, Theme.overlay ? Theme.overlay.height - y - 20 : 460)
            radius: 16
            elevation: 3
            borderColor: Theme.glassBorderBright
            MouseArea { anchors.fill: parent }
            Text { x: 16; y: 14; text: "Thông báo"; color: Theme.text; font.pixelSize: 17; font.weight: Font.DemiBold }
            AppButton {
                anchors.right: parent.right
                anchors.rightMargin: 12
                y: 9
                implicitHeight: 30
                fontSize: 12
                kind: "outline"
                icon: "check-check"
                text: "Đã đọc tất cả"
                enabled: Backend.unreadCount > 0
                onClicked: Backend.markAllNotificationsRead()
            }
            NotificationList {
                objectName: "notificationList"
                x: 12
                y: 50
                width: parent.width - 16
                height: parent.height - 62
                onItemClicked: notification => {
                    notificationPopover.visible = false
                    if (notification.eventId !== "")
                        shell.openEventDetail(notification.eventId)
                    else if (notification.type === "account_pending")
                        shell.page = "settings"
                }
            }
        }
    }

    PopupMenu {
        id: accountMenu
        entries: [
            { key: "settings", text: "Cài đặt tài khoản", icon: "settings" },
            { key: "refresh", text: "Tải lại dữ liệu", icon: "refresh-cw" },
            { key: "logout", text: "Đăng xuất", icon: "log-out", danger: true }
        ]
        onTriggered: key => {
            if (key === "settings") shell.page = "settings"
            else if (key === "refresh") Backend.refreshAll()
            else Backend.logout()
        }
    }

    CtvFormDialog { id: ctvForm }
    CtvDetailDialog { id: ctvDetail }
    EventFormDialog { id: eventForm }
    InviteDialog { id: inviteDialog }
    EventDetailDialog { id: eventDetail; shell: shell }
    ConfirmDialog { id: confirmDialog; z: 150 }
}
