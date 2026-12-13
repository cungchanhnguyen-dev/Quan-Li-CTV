import QtQuick
import SStudio

// Ô nhập kèm danh sách thả xuống các giá trị có sẵn để chọn nhanh; vẫn gõ tay được giá trị khác.
// Danh sách được vẽ ở lớp phủ chung (Theme.overlay), mở khi bấm vào ô hoặc gõ, đóng khi chọn hoặc bấm ra ngoài.
AppTextField {
    id: root
    property var options: []   // mảng chuỗi

    // Đang gõ thì chỉ hiện các lựa chọn chứa chữ đã gõ; ô trống hoặc đã khớp đúng một lựa chọn thì hiện tất cả.
    readonly property var matches: {
        const typed = text.trim().toLowerCase()
        if (typed === "" || options.some(o => o.toLowerCase() === typed))
            return options
        return options.filter(o => o.toLowerCase().indexOf(typed) >= 0)
    }

    Connections {
        target: root.field
        function onPressed() { popup.show() }
        function onTextEdited() { popup.show() }
        function onActiveFocusChanged() { if (!root.field.activeFocus) popup.visible = false }
    }

    Item {
        id: popup
        objectName: "comboPopup"
        parent: Theme.overlay
        anchors.fill: parent
        z: 400
        visible: false

        property real px: 0
        property real fieldTop: 0
        readonly property real panelHeight: Math.min(root.matches.length * 36 + 12, 232)
        // Không đủ chỗ phía dưới thì mở lên trên.
        readonly property bool above: fieldTop + root.field.height + 4 + panelHeight > Theme.overlay.height - 8

        function show() {
            px = root.mapToItem(Theme.overlay, 0, 0).x
            fieldTop = root.field.mapToItem(Theme.overlay, 0, 0).y
            visible = true
        }

        // Bấm ra ngoài: đóng danh sách nhưng vẫn để cú bấm đi tiếp tới nút / ô bên dưới.
        MouseArea {
            anchors.fill: parent
            onPressed: mouse => { popup.visible = false; mouse.accepted = false }
            onWheel: wheel => wheel.accepted = true
        }

        GlassPanel {
            visible: root.matches.length > 0
            x: popup.px
            y: popup.above ? popup.fieldTop - popup.panelHeight - 4 : popup.fieldTop + root.field.height + 4
            width: root.width
            height: popup.panelHeight
            radius: 10
            elevation: 3
            borderColor: Theme.glassBorderBright

            MouseArea { anchors.fill: parent }

            ListView {
                anchors.fill: parent
                anchors.margins: 6
                clip: true
                model: root.matches
                boundsBehavior: Flickable.StopAtBounds
                delegate: Rectangle {
                    id: option
                    required property int index
                    required property string modelData
                    objectName: "comboOption" + index
                    width: ListView.view.width
                    height: 36
                    radius: 7
                    color: optionArea.containsMouse ? Theme.hoverFill : (modelData === root.text ? Theme.chipFill : "transparent")
                    Text {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        verticalAlignment: Text.AlignVCenter
                        elide: Text.ElideRight
                        text: option.modelData
                        color: Theme.text
                        font.pixelSize: 14
                    }
                    MouseArea {
                        id: optionArea
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: {
                            // Đóng danh sách trước: gán chữ làm danh sách lọc lại và hủy chính dòng đang xử lý cú bấm này.
                            const chosen = option.modelData
                            popup.visible = false
                            root.text = chosen
                        }
                    }
                }
            }
        }
    }
}
