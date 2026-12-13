import QtQuick
import SStudio

// Thẻ lời mời cộng tác trên app CTV: ảnh bìa, tên giải, ngày, địa điểm, vị trí và hai nút phản hồi.
GlassPanel {
    id: root
    // Một dòng của Backend.pendingInvitations
    property var invitation: ({})
    property bool busy: false
    signal accepted()
    signal declined()
    signal opened()

    radius: 16
    implicitHeight: content.implicitHeight + 34

    MouseArea {
        anchors.fill: parent
        onClicked: root.opened()
    }

    Column {
        id: content
        x: 16
        y: 17
        width: parent.width - 32
        spacing: 0

        Item {
            width: parent.width
            height: width * 144 / 289

            EventCover {
                anchors.fill: parent
                radius: 12
                source: root.invitation.coverUrl || ""
            }
            Rectangle {
                x: 12
                y: 12
                height: 30
                width: chip.implicitWidth + 24
                radius: 11
                color: Theme.glassFill
                opacity: 0.96
                Row {
                    id: chip
                    anchors.centerIn: parent
                    spacing: 8
                    Icon { name: "users"; size: 17; color: Theme.primary; anchors.verticalCenter: parent.verticalCenter }
                    Text {
                        text: "Lời mời cộng tác"
                        color: Theme.primary
                        font.pixelSize: 13
                        font.weight: Font.Medium
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }
            }
        }

        Item { width: 1; height: 15 }
        Text {
            x: 4
            width: parent.width - 4
            text: root.invitation.eventName || ""
            color: Theme.text
            font.pixelSize: 20
            font.weight: Font.DemiBold
            wrapMode: Text.WordWrap
            maximumLineCount: 2
            elide: Text.ElideRight
        }
        Item { width: 1; height: 12 }
        Column {
            x: 7
            spacing: 11
            InfoRow { icon: "calendar"; text: root.invitation.dateText || ""; maxTextWidth: content.width - 50 }
            InfoRow { icon: "map-pin"; text: root.invitation.venue || ""; maxTextWidth: content.width - 50 }
            InfoRow { icon: "briefcase"; text: root.invitation.position || ""; maxTextWidth: content.width - 50 }
        }

        Item { width: 1; height: (root.invitation.conflictText || "") !== "" ? 12 : 0 }
        Rectangle {
            visible: (root.invitation.conflictText || "") !== ""
            width: parent.width
            height: visible ? warning.implicitHeight + 16 : 0
            radius: 10
            color: Theme.amberBadge
            Icon { id: warnIcon; name: "triangle-alert"; size: 18; color: Theme.amber; x: 10; y: 9 }
            Text {
                id: warning
                x: 36
                y: 8
                width: parent.width - 46
                text: root.invitation.conflictText || ""
                color: Theme.amberText
                font.pixelSize: 12
                wrapMode: Text.WordWrap
            }
        }

        Item { width: 1; height: 16 }
        Row {
            width: parent.width
            spacing: 12
            AppButton {
                width: (parent.width - 12) * 0.52
                implicitHeight: 47
                objectName: "acceptButton"
                text: "Đồng ý"
                icon: "check"
                fontSize: 17
                enabled: !root.busy
                onClicked: root.accepted()
            }
            AppButton {
                width: (parent.width - 12) * 0.48
                implicitHeight: 47
                objectName: "declineButton"
                text: "Từ chối"
                icon: "x"
                kind: "outline"
                fontSize: 17
                enabled: !root.busy
                onClicked: root.declined()
            }
        }
    }
}
