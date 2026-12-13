import QtQuick
import SStudio

// Khung app CTV (Android): đầu trang, trang hiện tại, điều hướng dưới cùng và các lớp phủ.
Item {
    id: shell
    property string page: "home"

    function openInvitation(id) { detail.openFor(id) }
    function accept(invitation) { Backend.respondInvitation(invitation.id, true, "") }
    function askDecline(invitation) { declineDialog.openFor(invitation) }

    readonly property var pages: ({
        "home": "HomePage.qml",
        "schedule": "MySchedulePage.qml",
        "jobs": "MyJobsPage.qml",
        "account": "AccountPage.qml"
    })

    // --- Đầu trang ---
    Item {
        id: header
        width: parent.width
        height: 96

        Logo {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 28
            markHeight: 36
            fontSize: 24
        }
        IconButton {
            anchors.right: parent.right
            anchors.rightMargin: 11
            y: 27
            size: 37
            iconSize: 20
            icon: "bell"
            badge: Backend.unreadCount > 0
            onClicked: notificationSheet.open()
        }
    }

    Rectangle {
        id: offlineBanner
        visible: Backend.loaded && Backend.loadError !== ""
        anchors.top: header.bottom
        x: 11
        width: parent.width - 22
        height: visible ? bannerText.implicitHeight + 16 : 0
        radius: 10
        color: Theme.amberBadge
        Icon { x: 10; y: 9; name: "wifi-off"; size: 16; color: Theme.amberText }
        Text {
            id: bannerText
            x: 34
            y: 8
            width: parent.width - 44
            text: "Mất kết nối máy chủ. Chạm để thử lại."
            color: Theme.amberText
            font.pixelSize: 12
            wrapMode: Text.WordWrap
        }
        MouseArea { anchors.fill: parent; onClicked: Backend.refreshAll() }
    }

    Loader {
        id: pageLoader
        anchors.top: offlineBanner.visible ? offlineBanner.bottom : header.bottom
        anchors.topMargin: offlineBanner.visible ? 8 : 0
        anchors.bottom: nav.top
        width: parent.width
        source: shell.pages[shell.page]
        onLoaded: item.shell = shell
        visible: Backend.loaded
    }
    StateView {
        anchors.fill: pageLoader
        visible: !Backend.loaded
        kind: Backend.loadError !== "" ? "error" : "loading"
        title: Backend.loadError !== "" ? "Không tải được dữ liệu" : "Đang tải dữ liệu..."
        message: Backend.loadError
        actionText: Backend.loadError !== "" ? "Thử lại" : ""
        onAction: Backend.refreshAll()
    }

    BottomNavigation {
        id: nav
        objectName: "bottomNav"
        width: parent.width
        anchors.bottom: parent.bottom
        current: shell.page
        onNavigate: key => shell.page = key
    }

    InvitationDetail {
        id: detail
        shell: shell
    }

    // --- Từ chối kèm lý do ---
    ModalDialog {
        id: declineDialog
        property var invitation: ({})
        function openFor(target) {
            invitation = target
            reason.text = ""
            open()
        }
        title: "Từ chối lời mời"
        subtitle: (invitation.eventName || "") + " · " + (invitation.position || "")
        dialogWidth: 318
        z: 150

        Connections {
            target: Backend
            enabled: declineDialog.opened
            function onActionFinished(action, ok, message) {
                if (action !== "respondInvitation")
                    return
                if (ok)
                    declineDialog.close()
                else
                    declineDialog.errorText = message
            }
        }

        AppTextField {
            id: reason
            objectName: "declineReason"
            width: parent.width
            label: "Lý do (không bắt buộc)"
            placeholder: "Ví dụ: bận lịch cá nhân"
            maximumLength: 200
        }
        Text {
            width: parent.width
            text: "Quản lý sẽ thấy phản hồi và lý do của bạn ngay."
            color: Theme.textMuted
            font.pixelSize: 12
            wrapMode: Text.WordWrap
        }

        footer: [
            AppButton { text: "Quay lại"; kind: "outline"; fontSize: 14; onClicked: declineDialog.close() },
            AppButton {
                objectName: "declineConfirm"
                text: "Từ chối"
                kind: "danger"
                icon: "x"
                fontSize: 14
                busy: Backend.busy
                onClicked: Backend.respondInvitation(declineDialog.invitation.id, false, reason.text)
            }
        ]
    }

    // --- Thông báo ---
    ModalDialog {
        id: notificationSheet
        title: "Thông báo"
        dialogWidth: 326
        z: 140

        NotificationList {
            width: parent.width
            height: 380
            onItemClicked: notification => {
                notificationSheet.close()
                if (notification.invitationId !== "")
                    shell.openInvitation(notification.invitationId)
            }
        }

        footer: [
            AppButton {
                text: "Đã đọc tất cả"
                kind: "outline"
                icon: "check-check"
                fontSize: 14
                enabled: Backend.unreadCount > 0
                onClicked: Backend.markAllNotificationsRead()
            }
        ]
    }
}
