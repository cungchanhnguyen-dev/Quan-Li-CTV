import QtQuick
import SStudio

// Thẻ giải đấu nổi bật: ảnh bìa, tên giải, ngày, địa điểm và thanh tình trạng phản hồi CTV.
GlassPanel {
    id: root
    // QVariantMap từ Backend.selectedEvent / Backend.eventById
    property var event: ({})
    property bool showSwitcher: false
    signal previousRequested()
    signal nextRequested()
    signal detailsRequested()

    readonly property bool hasEvent: event.id !== undefined

    implicitHeight: 264
    radius: 22

    EventCover {
        id: cover
        x: 24
        y: 26
        width: Math.min(315, root.width * 0.38)
        height: root.height - 69
        source: root.hasEvent ? root.event.coverUrl : ""
        opacity: root.hasEvent && root.event.cancelled ? 0.45 : 1
    }

    Item {
        id: info
        anchors.left: cover.right
        anchors.leftMargin: 23
        anchors.right: parent.right
        anchors.rightMargin: 12
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        visible: root.hasEvent

        Row {
            y: 20
            x: 1
            spacing: 10
            Rectangle {
                height: 32
                width: chipRow.implicitWidth + 26
                radius: 12
                color: Theme.chipFill
                Row {
                    id: chipRow
                    anchors.centerIn: parent
                    spacing: 9
                    Icon { name: "gamepad-2"; size: 19; color: Theme.primary; anchors.verticalCenter: parent.verticalCenter }
                    Text {
                        text: root.event.category || ""
                        color: Theme.primary
                        font.pixelSize: 14
                        font.weight: Font.Medium
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }
            }
            StatusBadge {
                visible: root.event.cancelled === true || root.event.isPast === true
                statusKey: root.event.cancelled ? "cancelled" : "past"
                anchors.verticalCenter: parent.verticalCenter
            }
        }

        Row {
            visible: root.showSwitcher
            anchors.right: parent.right
            anchors.rightMargin: 4
            y: 18
            spacing: 6
            IconButton { icon: "chevron-left"; size: 34; onClicked: root.previousRequested() }
            IconButton { icon: "chevron-right"; size: 34; onClicked: root.nextRequested() }
        }

        Text {
            x: 3
            y: 58
            width: parent.width - 10
            text: root.event.name || ""
            color: Theme.text
            font.pixelSize: 26
            font.weight: Font.DemiBold
            elide: Text.ElideRight
        }

        Row {
            x: 5
            y: 101
            spacing: 22
            InfoRow { icon: "calendar"; text: root.event.dateText || ""; color: Theme.text; fontSize: 16.5 }
            Rectangle { width: 1; height: 22; color: Theme.glassBorderBright; anchors.verticalCenter: parent.verticalCenter }
            InfoRow {
                icon: "map-pin"
                text: root.event.venue || ""
                color: Theme.text
                fontSize: 16.5
                maxTextWidth: info.width - 260
            }
        }

        GlassPanel {
            y: 144
            width: parent.width
            height: 105
            radius: 14
            fill: Theme.glassFillLight
            shadow: false

            Text {
                x: 14
                y: 13
                text: "Tình trạng phản hồi CTV"
                color: Theme.text
                font.pixelSize: 15
                font.weight: Font.Medium
            }
            Text {
                anchors.right: parent.right
                anchors.rightMargin: 14
                y: 14
                text: (root.event.invited || 0) + " CTV"
                color: Theme.text
                font.pixelSize: 15
            }
            ResponseBar {
                x: 13
                y: 44
                width: parent.width - 26
                accepted: root.event.accepted || 0
                declined: root.event.declined || 0
                pending: root.event.pending || 0
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.detailsRequested()
            }
        }
    }
}
