import QtQuick
import SStudio

// Ô nhập ngày (dd.MM.yyyy) kèm bảng lịch tháng thả xuống để chọn nhanh; vẫn gõ tay được.
// Bảng lịch được vẽ ở lớp phủ chung (Theme.overlay), mở khi bấm vào ô và đóng khi chọn ngày hoặc bấm ra ngoài.
AppTextField {
    id: root
    placeholder: "dd.MM.yyyy"
    icon: "calendar"
    maximumLength: 10

    // Ngày đang ghi trong ô, hoặc null nếu ô trống / chưa đúng dạng.
    readonly property var selected: parse(text)

    function parse(value) {
        const m = /^(\d{1,2})\.(\d{1,2})\.(\d{4})$/.exec(value.trim())
        if (!m)
            return null
        const d = new Date(Number(m[3]), Number(m[2]) - 1, Number(m[1]))
        return d.getMonth() === Number(m[2]) - 1 ? d : null
    }
    function sameDay(a, b) {
        return !!a && !!b && a.getFullYear() === b.getFullYear() && a.getMonth() === b.getMonth() && a.getDate() === b.getDate()
    }
    function pick(day) {
        text = Theme.pad2(day.getDate()) + "." + Theme.pad2(day.getMonth() + 1) + "." + day.getFullYear()
        popup.visible = false
    }

    onSelectedChanged: if (popup.visible && selected) popup.showMonth(selected)

    Connections {
        target: root.field
        function onPressed() { popup.show() }
        function onActiveFocusChanged() {
            if (root.field.activeFocus)
                popup.show()
            else
                popup.visible = false
        }
    }

    Item {
        id: popup
        objectName: "calendarPopup"
        parent: Theme.overlay
        anchors.fill: parent
        z: 400
        visible: false

        property real px: 0
        property real py: 0
        property int viewYear: 2000
        property int viewMonth: 0
        property var today: new Date()
        // Số ô trống trước ngày 1 (tuần bắt đầu từ thứ Hai).
        readonly property int offset: (new Date(viewYear, viewMonth, 1).getDay() + 6) % 7

        function showMonth(day) {
            viewYear = day.getFullYear()
            viewMonth = day.getMonth()
        }
        function shift(months) {
            const m = viewMonth + months
            viewYear += Math.floor(m / 12)
            viewMonth = ((m % 12) + 12) % 12
        }
        function show() {
            if (visible)
                return
            today = new Date()
            showMonth(root.selected || today)
            const p = root.field.mapToItem(Theme.overlay, 0, 0)
            px = Math.max(8, Math.min(p.x, Theme.overlay.width - panel.width - 8))
            // Không đủ chỗ phía dưới thì mở lên trên.
            py = p.y + root.field.height + 4 + panel.height > Theme.overlay.height - 8
                ? p.y - panel.height - 4 : p.y + root.field.height + 4
            visible = true
        }

        // Bấm ra ngoài: đóng lịch nhưng vẫn để cú bấm đi tiếp tới nút / ô bên dưới.
        MouseArea {
            anchors.fill: parent
            onPressed: mouse => { popup.visible = false; mouse.accepted = false }
            onWheel: wheel => wheel.accepted = true
        }

        GlassPanel {
            id: panel
            x: popup.px
            y: popup.py
            width: 262
            height: 312
            radius: 12
            elevation: 3
            borderColor: Theme.glassBorderBright

            MouseArea { anchors.fill: parent }

            IconButton {
                x: 10
                y: 10
                size: 30
                framed: false
                icon: "chevron-left"
                onClicked: popup.shift(-1)
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 16
                text: "Tháng " + (popup.viewMonth + 1) + ", " + popup.viewYear
                color: Theme.text
                font.pixelSize: 14
                font.weight: Font.DemiBold
            }
            IconButton {
                anchors.right: parent.right
                anchors.rightMargin: 10
                y: 10
                size: 30
                framed: false
                icon: "chevron-right"
                onClicked: popup.shift(1)
            }

            Row {
                x: 12
                y: 48
                Repeater {
                    model: ["T2", "T3", "T4", "T5", "T6", "T7", "CN"]
                    Text {
                        required property string modelData
                        width: 34
                        height: 22
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        text: modelData
                        color: Theme.textMuted
                        font.pixelSize: 11
                        font.weight: Font.Medium
                    }
                }
            }

            Grid {
                x: 12
                y: 74
                columns: 7
                Repeater {
                    model: 42
                    Item {
                        id: cell
                        required property int index
                        readonly property var day: new Date(popup.viewYear, popup.viewMonth, 1 - popup.offset + index)
                        readonly property bool inMonth: day.getMonth() === popup.viewMonth
                        readonly property bool isSelected: root.sameDay(day, root.selected)
                        readonly property bool isToday: root.sameDay(day, popup.today)
                        width: 34
                        height: 32

                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: 1
                            radius: 8
                            color: cell.isSelected ? Theme.primary : (cellArea.containsMouse ? Theme.hoverFill : "transparent")
                            border.color: cell.isToday && !cell.isSelected ? Theme.primary : "transparent"
                            border.width: 1
                        }
                        Text {
                            anchors.centerIn: parent
                            text: cell.day.getDate()
                            color: cell.isSelected ? Theme.textOnPrimary : (cell.inMonth ? Theme.text : Theme.textMuted)
                            opacity: cell.inMonth || cell.isSelected ? 1 : 0.6
                            font.pixelSize: 13
                            font.weight: cell.isSelected || cell.isToday ? Font.DemiBold : Font.Normal
                        }
                        MouseArea {
                            id: cellArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.pick(cell.day)
                        }
                    }
                }
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 12
                text: "Hôm nay"
                color: Theme.primary
                font.pixelSize: 13
                font.weight: Font.DemiBold
                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -6
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.pick(new Date())
                }
            }
        }
    }
}
