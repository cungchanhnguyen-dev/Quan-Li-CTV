import QtQuick
import QtQuick.Window
import SStudio

// Cửa sổ gốc. Toàn bộ giao diện nằm trong `stage`, được thu phóng đồng đều theo kích thước cửa sổ:
//  - Bản quản lý (desktop): thiết kế trên khung 1118x838, giãn thêm theo chiều rộng/cao còn dư.
//  - App CTV (mobile): thiết kế trên bề rộng 342, chiều cao cuộn tự do.
Window {
    id: window
    width: 1536
    height: 1024
    minimumWidth: 340
    minimumHeight: 560
    // Trong trình duyệt (WebAssembly) cửa sổ chiếm trọn trang, không có khung tiêu đề.
    visible: true
    Component.onCompleted: if (Qt.platform.os === "wasm") visibility = Window.FullScreen
    title: "Studio - Quản lý cộng tác viên"
    color: Theme.bgDeep

    readonly property bool isAndroid: Qt.platform.os === "android"
    readonly property bool signedIn: Backend.sessionState === "signedIn"
    readonly property bool mobileUi: signedIn ? !Backend.isManager : (isAndroid || width < height)
    readonly property real columnWidth: mobileUi ? (isAndroid ? width : Math.min(width, height * 0.56)) : width
    readonly property real uiScale: mobileUi ? columnWidth / 342 : Math.min(width / 1118, height / 838)

    AppBackground { anchors.fill: parent }

    Item {
        id: stage
        x: (window.width - window.columnWidth) / 2
        width: window.columnWidth / window.uiScale
        height: window.height / window.uiScale
        scale: window.uiScale
        transformOrigin: Item.TopLeft
        Component.onCompleted: Theme.overlay = stage

        Loader {
            id: shellLoader
            anchors.fill: parent
            sourceComponent: {
                if (!window.signedIn)
                    return loginComponent
                if (Backend.isManager)
                    return window.isAndroid ? managerOnPhoneComponent : managerComponent
                return ctvComponent
            }
        }

        Toast {
            id: toast
            bottomOffset: window.mobileUi && window.signedIn ? 104 : 28
        }
    }

    Component { id: loginComponent; LoginPage { mobile: window.mobileUi } }
    Component { id: managerComponent; ManagerShell {} }
    Component { id: ctvComponent; CtvShell {} }
    Component {
        id: managerOnPhoneComponent
        Item {
            StateView {
                anchors.fill: parent
                kind: "empty"
                icon: "monitor"
                title: "Tài khoản quản lý dùng bản Windows"
                message: "Ứng dụng Android dành cho cộng tác viên. Hãy đăng nhập tài khoản quản lý trên bản máy tính."
                actionText: "Đăng xuất"
                onAction: Backend.logout()
            }
        }
    }

    Connections {
        target: Backend
        function onActionFinished(action, ok, message) {
            toast.show(message, ok)
        }
        // Trên máy tính, tài khoản CTV dùng giao diện điện thoại nên thu cửa sổ về tỉ lệ dọc;
        // tài khoản quản lý đăng nhập khi cửa sổ đang dọc thì mở lại cỡ ngang.
        function onSessionStateChanged() {
            if (window.isAndroid || !window.signedIn || window.visibility !== Window.Windowed)
                return
            if (!Backend.isManager && window.width > window.height) {
                window.width = 390
                window.height = 844
            } else if (Backend.isManager && window.width < window.height) {
                window.width = Math.min(1536, Screen.desktopAvailableWidth - 40)
                window.height = Math.min(1024, Screen.desktopAvailableHeight - 60)
                window.x = Screen.virtualX + (Screen.width - window.width) / 2
                window.y = Screen.virtualY + Math.max(0, (Screen.desktopAvailableHeight - window.height) / 2)
            }
        }
    }
}
