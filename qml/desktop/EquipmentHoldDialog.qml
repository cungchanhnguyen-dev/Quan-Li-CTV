import QtQuick
import SStudio

// Danh sách thiết bị được giữ trước cho một sự kiện; thêm, đổi số lượng hoặc bỏ giữ tại đây.
// Máy chủ từ chối nếu thiết bị đã được giữ hết cho sự kiện khác trùng ngày.
ModalDialog {
    id: root
    property string eventId
    readonly property var event: Equipment.eventsById[eventId] || ({})
    readonly property var held: Backend.equipmentReservations.filter(r => r.event_id === root.eventId)

    function openFor(id) {
        eventId = id
        assetPick.text = ""
        quantity.text = "1"
        open()
    }
    function add() {
        errorText = ""
        const typed = assetPick.text.trim()
        const chosen = Equipment.assetOptions.find(o => o.label === typed)
        const count = parseInt(quantity.text)
        if (!chosen) {
            errorText = "Hãy chọn một thiết bị trong danh sách."
            return
        }
        if (!(count >= 1)) {
            errorText = "Số lượng phải từ 1 trở lên."
            return
        }
        // Thiết bị đã có trong danh sách: đổi số lượng của dòng đó.
        const existing = held.find(r => r.asset_id === chosen.value)
        Backend.saveEquipment("equipment_reservations", existing ? existing.id : "",
                              existing ? { quantity: count } : { event_id: eventId, asset_id: chosen.value, quantity: count },
                              "Đã giữ thiết bị cho sự kiện.")
    }

    title: "Thiết bị giữ cho sự kiện"
    subtitle: event.code === undefined ? "" : event.code + " · " + event.name + " · " + Equipment.dateText(event.depart_date) + " – "
                                             + Equipment.dateText(event.return_date)
    dialogWidth: 660

    Connections {
        target: Backend
        enabled: root.opened
        function onActionFinished(action, ok, message) {
            if (action !== "saveEquipment" && action !== "deleteEquipment")
                return
            root.errorText = ok ? "" : message
            if (ok && action === "saveEquipment") {
                assetPick.text = ""
                quantity.text = "1"
            }
        }
    }

    Row {
        width: parent.width
        spacing: 10
        ComboField {
            id: assetPick
            objectName: "holdAsset"
            width: parent.width - quantity.width - addButton.width - 20
            label: "Thiết bị"
            placeholder: "Gõ mã hoặc tên để tìm rồi chọn"
            options: Equipment.assetOptions.map(o => o.label)
        }
        AppTextField {
            id: quantity
            objectName: "holdQuantity"
            width: 90
            label: "Số lượng"
            maximumLength: 5
            inputMethodHints: Qt.ImhDigitsOnly
        }
        AppButton {
            id: addButton
            objectName: "holdAdd"
            anchors.bottom: parent.bottom
            implicitHeight: 40
            fontSize: 14
            text: "Giữ"
            icon: "plus"
            busy: Backend.busy
            onClicked: root.add()
        }
    }

    Column {
        width: parent.width
        spacing: 0

        Text {
            visible: root.held.length === 0
            width: parent.width
            topPadding: 14
            bottomPadding: 14
            horizontalAlignment: Text.AlignHCenter
            text: "Chưa giữ thiết bị nào cho sự kiện này."
            color: Theme.textMuted
            font.pixelSize: 14
        }
        Repeater {
            model: root.held
            delegate: Item {
                id: line
                required property var modelData
                required property int index
                readonly property var asset: Equipment.assetsById[modelData.asset_id] || ({})
                width: parent.width
                height: 46

                Rectangle { width: parent.width; height: 1; color: Theme.divider; visible: line.index > 0 }
                Text {
                    x: 2
                    width: parent.width - 250
                    anchors.verticalCenter: parent.verticalCenter
                    text: (line.asset.code || "?") + " · " + (line.asset.name || "")
                    color: Theme.text
                    font.pixelSize: 15
                    elide: Text.ElideRight
                }
                Text {
                    x: parent.width - 240
                    width: 70
                    anchors.verticalCenter: parent.verticalCenter
                    text: line.modelData.quantity + " " + (line.asset.unit || "")
                    color: Theme.textSoft
                    font.pixelSize: 14
                    elide: Text.ElideRight
                }
                Text {
                    x: parent.width - 164
                    width: 120
                    anchors.verticalCenter: parent.verticalCenter
                    // Tình hình hiện tại của thiết bị, để biết đã sẵn trong kho hay chưa.
                    text: line.asset.id === undefined ? "" : line.asset.is_lost ? "Thất lạc"
                          : line.asset.out_quantity > 0 ? (line.asset.status === "repair" ? "Đang sửa" : "Đang mang đi") : "Trong kho"
                    color: line.asset.is_lost ? Theme.redText : line.asset.out_quantity > 0 ? Theme.amberText : Theme.greenText
                    font.pixelSize: 13
                    font.weight: Font.Medium
                }
                IconButton {
                    objectName: "holdRemove" + line.index
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    size: 34
                    framed: false
                    icon: "trash"
                    iconColor: Theme.red
                    onClicked: Backend.deleteEquipment("equipment_reservations", line.modelData.id, "Đã bỏ giữ thiết bị.")
                }
            }
        }
    }

    footer: [
        AppButton { text: "Đóng"; kind: "outline"; onClicked: root.close() }
    ]
}
