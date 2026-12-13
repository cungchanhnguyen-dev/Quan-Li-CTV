import QtQuick
import SStudio

// Nhãn trạng thái dạng viên thuốc: pending / accepted / declined / none / inactive / cancelled / expired...
Rectangle {
    id: root
    property string statusKey: "none"
    property string text: Theme.statusText(statusKey)
    property real fontSize: 14

    readonly property var look: {
        switch (statusKey) {
        case "accepted": return { bg: Theme.greenBadge, fg: Theme.greenText, ic: Theme.greenText, icon: "check" }
        case "pending": return { bg: Theme.amberBadge, fg: Theme.amberText, ic: Theme.amberText, icon: "clock" }
        case "declined": return { bg: Theme.redBadge, fg: Theme.redText, ic: Theme.redText, icon: "x" }
        case "cancelled": return { bg: Theme.redBadge, fg: Theme.redText, ic: Theme.redText, icon: "calendar-x" }
        case "inactive": return { bg: Theme.greyBadge, fg: Theme.textSoft, ic: Theme.textSoft, icon: "ban" }
        case "expired": return { bg: Theme.greyBadge, fg: Theme.textSoft, ic: Theme.textSoft, icon: "timer" }
        case "past": return { bg: Theme.greyBadge, fg: Theme.textSoft, ic: Theme.textSoft, icon: "calendar-check" }
        case "scheduled": return { bg: Theme.chipFill, fg: Theme.primary, ic: Theme.primary, icon: "calendar" }
        default: return { bg: Theme.greyBadge, fg: Theme.textSoft, ic: Theme.textSoft, icon: "send" }
        }
    }

    implicitHeight: fontSize * 2.28
    implicitWidth: row.implicitWidth + fontSize * 1.7
    radius: height / 2
    color: look.bg

    Row {
        id: row
        anchors.centerIn: parent
        spacing: root.fontSize * 0.5
        Icon {
            name: root.look.icon
            size: root.fontSize * 1.28
            color: root.look.ic
            strokeWidth: 2.4
            anchors.verticalCenter: parent.verticalCenter
        }
        Text {
            text: root.text
            color: root.look.fg
            font.pixelSize: root.fontSize
            font.weight: Font.DemiBold
            anchors.verticalCenter: parent.verticalCenter
        }
    }
}
