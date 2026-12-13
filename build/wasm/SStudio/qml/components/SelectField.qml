import QtQuick
import SStudio

// Ô chọn một giá trị từ danh sách. Danh sách thả xuống được vẽ ở lớp phủ chung (Theme.overlay).
Column {
    id: root
    property string label
    property var options: []          // mảng chuỗi
    property string value
    property string placeholder: "Chọn..."
    property string emptyOptionText   // khác rỗng => thêm lựa chọn "tất cả" ở đầu (giá trị "")
    property real fieldHeight: 40
    property real dropdownMinWidth: 0 // danh sách thả xuống rộng hơn ô chọn khi các lựa chọn dài
    signal activated(string value)

    spacing: 6

    readonly property var rows: emptyOptionText !== "" ? [""].concat(options) : options
    function displayText(v) { return v === "" ? emptyOptionText : v }

    Text {
        visible: root.label !== ""
        text: root.label
        color: Theme.textSoft
        font.pixelSize: 13
        font.weight: Font.Medium
    }

    Rectangle {
        id: box
        width: root.width
        height: root.fieldHeight
        radius: 10
        color: Theme.fieldFill
        border.color: dropdown.visible ? Theme.primary : Theme.fieldBorder
        border.width: dropdown.visible ? 1.5 : 1

        Text {
            anchors.left: parent.left
            anchors.right: chevron.left
            anchors.leftMargin: 14
            anchors.verticalCenter: parent.verticalCenter
            elide: Text.ElideRight
            text: root.value !== "" ? root.value : (root.emptyOptionText !== "" ? root.emptyOptionText : root.placeholder)
            color: root.value !== "" ? Theme.text : Theme.textMuted
            font.pixelSize: 15
        }
        Icon {
            id: chevron
            name: "chevron-down"
            size: 18
            color: Theme.textSoft
            anchors.right: parent.right
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
        }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: dropdown.visible ? dropdown.visible = false : dropdown.show()
        }
    }

    Item {
        id: dropdown
        parent: Theme.overlay
        anchors.fill: parent
        z: 400
        visible: false

        property real px: 0
        property real py: 0
        function show() {
            const p = box.mapToItem(Theme.overlay, 0, 0)
            const wanted = Math.min(root.rows.length * 36 + 12, 232)
            px = Math.max(8, Math.min(p.x, Theme.overlay.width - Math.max(box.width, root.dropdownMinWidth) - 8))
            // Không đủ chỗ phía dưới thì mở lên trên.
            py = p.y + box.height + 4 + wanted > Theme.overlay.height - 8 ? p.y - wanted - 4 : p.y + box.height + 4
            visible = true
        }

        MouseArea {
            anchors.fill: parent
            onClicked: dropdown.visible = false
            onWheel: wheel => wheel.accepted = true
        }
        GlassPanel {
            x: dropdown.px
            y: dropdown.py
            width: Math.max(box.width, root.dropdownMinWidth)
            height: Math.min(root.rows.length * 36 + 12, 232)
            radius: 10
            elevation: 3
            borderColor: Theme.glassBorderBright

            ListView {
                anchors.fill: parent
                anchors.margins: 6
                clip: true
                model: root.rows
                boundsBehavior: Flickable.StopAtBounds
                delegate: Rectangle {
                    id: option
                    required property string modelData
                    width: ListView.view.width
                    height: 36
                    radius: 7
                    color: optionArea.containsMouse ? Theme.hoverFill : (modelData === root.value ? Theme.chipFill : "transparent")
                    Text {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        verticalAlignment: Text.AlignVCenter
                        elide: Text.ElideRight
                        text: root.displayText(option.modelData)
                        color: Theme.text
                        font.pixelSize: 14
                    }
                    MouseArea {
                        id: optionArea
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: {
                            // Không tự gán `value` để không phá binding của nơi dùng; nơi dùng cập nhật trong onActivated.
                            dropdown.visible = false
                            root.activated(option.modelData)
                        }
                    }
                }
            }
        }
    }
}
