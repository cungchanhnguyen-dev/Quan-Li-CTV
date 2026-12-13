import QtQuick
import SStudio

// Tạo / sửa giải đấu: ảnh bìa, tên giải, ngày giờ, địa điểm, hạn phản hồi và các vị trí công việc cần CTV.
ModalDialog {
    id: root
    property string eventId
    readonly property bool editing: eventId !== ""
    // Đường link ảnh bìa sẽ lưu cùng giải; rỗng = ảnh mặc định của app.
    property string coverUrl

    function openFor(id) {
        eventId = id || ""
        const ev = editing ? Backend.eventById(eventId) : {}
        coverUrl = ev.coverUrl || ""
        name.text = ev.name || ""
        category.text = ev.category || "Sự kiện Esports"
        venue.text = ev.venue || ""
        startDate.text = ev.startDate || ""
        endDate.text = ev.endDate || ""
        startTime.text = ev.startTime || "08:00"
        endTime.text = ev.endTime || "17:00"
        deadlineDate.text = ev.deadlineDate || ""
        deadlineTime.text = ev.deadlineTime || "18:00"
        positions.clear()
        const list = ev.positions || []
        for (let i = 0; i < list.length; ++i)
            positions.append({ name: list[i].name, quantity: String(list[i].quantity) })
        if (positions.count === 0)
            positions.append({ name: "", quantity: "1" })
        open()
        name.field.forceActiveFocus()
    }
    function submit() {
        errorText = ""
        const rows = []
        for (let i = 0; i < positions.count; ++i) {
            const row = positions.get(i)
            rows.push({ name: row.name, quantity: parseInt(row.quantity) || 0 })
        }
        Backend.saveEvent(eventId, {
            name: name.text, category: category.text, venue: venue.text,
            startDate: startDate.text, endDate: endDate.text, startTime: startTime.text, endTime: endTime.text,
            deadlineDate: deadlineDate.text, deadlineTime: deadlineTime.text, positions: rows,
            coverUrl: coverUrl
        })
    }
    function pickCover() {
        errorText = ""
        Backend.pickEventCover()
    }

    title: editing ? "Sửa giải đấu" : "Tạo lịch giải"
    dialogWidth: 580

    ListModel { id: positions }

    Connections {
        target: Backend
        enabled: root.opened
        function onActionFinished(action, ok, message) {
            if (action !== "saveEvent")
                return
            if (ok)
                root.close()
            else
                root.errorText = message
        }
        function onCoverUploadFinished(ok, url, error) {
            root.errorText = ok ? "" : error
            if (ok)
                root.coverUrl = url
        }
    }

    Row {
        width: parent.width
        spacing: 14

        EventCover {
            id: coverPreview
            objectName: "eventCoverPreview"
            width: 168
            height: 96
            radius: 10
            source: root.coverUrl
        }
        Column {
            width: parent.width - coverPreview.width - parent.spacing
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8

            Text { text: "Ảnh bìa giải"; color: Theme.textSoft; font.pixelSize: 13; font.weight: Font.Medium }
            Row {
                spacing: 8
                AppButton {
                    objectName: "eventCoverPick"
                    text: Backend.uploadingCover ? "Đang tải lên..." : "Chọn ảnh từ máy"
                    icon: "camera"
                    kind: "outline"
                    implicitHeight: 34
                    fontSize: 13
                    busy: Backend.uploadingCover
                    onClicked: root.pickCover()
                }
                AppButton {
                    objectName: "eventCoverClear"
                    visible: root.coverUrl !== ""
                    text: "Dùng ảnh mặc định"
                    kind: "outline"
                    implicitHeight: 34
                    fontSize: 13
                    enabled: !Backend.uploadingCover
                    onClicked: root.coverUrl = ""
                }
            }
            Text {
                width: parent.width
                text: "JPG hoặc PNG, nên dùng ảnh ngang. Ảnh được thu nhỏ trước khi tải lên; ai có đường link ảnh đều xem được."
                color: Theme.textMuted
                font.pixelSize: 12
                wrapMode: Text.WordWrap
            }
        }
    }

    AppTextField { id: name; objectName: "eventName"; width: parent.width; label: "Tên giải"; placeholder: "Ví dụ: Chung kết Liên Quân Mobile"; maximumLength: 120 }
    Row {
        width: parent.width
        spacing: 12
        AppTextField { id: category; width: (parent.width - 12) * 0.42; label: "Loại sự kiện"; placeholder: "Sự kiện Esports" }
        AppTextField { id: venue; objectName: "eventVenue"; width: (parent.width - 12) * 0.58; label: "Địa điểm"; placeholder: "Ví dụ: Nhà thi đấu Phú Thọ"; icon: "map-pin" }
    }
    Row {
        width: parent.width
        spacing: 12
        readonly property real unit: (width - 36) / 4
        DateField { id: startDate; objectName: "eventDate"; width: parent.unit * 1.2; label: "Ngày bắt đầu" }
        // Để trống = giải diễn ra trong một ngày.
        DateField { id: endDate; objectName: "eventEndDate"; width: parent.unit * 1.2; label: "Ngày kết thúc"; placeholder: "Cùng ngày" }
        AppTextField { id: startTime; objectName: "eventStart"; width: parent.unit * 0.8; label: "Giờ bắt đầu"; placeholder: "HH:mm"; icon: "clock"; maximumLength: 5 }
        AppTextField { id: endTime; objectName: "eventEnd"; width: parent.unit * 0.8; label: "Giờ kết thúc"; placeholder: "HH:mm"; icon: "clock"; maximumLength: 5 }
    }
    Row {
        width: parent.width
        spacing: 12
        readonly property real unit: (width - 24) / 3
        DateField { id: deadlineDate; objectName: "eventDeadlineDate"; width: parent.unit; label: "Hạn phản hồi - ngày"; icon: "timer" }
        AppTextField { id: deadlineTime; objectName: "eventDeadlineTime"; width: parent.unit; label: "Hạn phản hồi - giờ"; placeholder: "HH:mm"; icon: "clock"; maximumLength: 5 }
    }

    Column {
        width: parent.width
        spacing: 8

        Text { text: "Vị trí công việc và số lượng CTV cần"; color: Theme.textSoft; font.pixelSize: 13; font.weight: Font.Medium }

        Repeater {
            model: positions
            delegate: Row {
                id: positionRow
                required property int index
                required property string name
                required property string quantity
                width: parent.width
                spacing: 10

                // Thả xuống các vai trò đang có của CTV để chọn; vẫn gõ được vị trí khác.
                ComboField {
                    width: parent.width - 100 - 40 - 20
                    icon: Theme.roleIcon(text)
                    options: Backend.specialties
                    placeholder: "Chọn hoặc gõ tên vị trí"
                    objectName: "positionName" + positionRow.index
                    text: positionRow.name
                    onTextChanged: if (text !== positionRow.name) positions.setProperty(positionRow.index, "name", text)
                }
                AppTextField {
                    width: 100
                    icon: "users"
                    placeholder: "SL"
                    maximumLength: 3
                    inputMethodHints: Qt.ImhDigitsOnly
                    objectName: "positionQuantity" + positionRow.index
                    text: positionRow.quantity
                    onTextChanged: if (text !== positionRow.quantity) positions.setProperty(positionRow.index, "quantity", text)
                }
                IconButton {
                    size: 40
                    icon: "trash"
                    iconColor: Theme.red
                    enabled: positions.count > 1
                    onClicked: positions.remove(positionRow.index)
                }
            }
        }

        AppButton {
            objectName: "addPosition"
            text: "Thêm vị trí"
            icon: "plus"
            kind: "outline"
            implicitHeight: 34
            fontSize: 13
            onClicked: positions.append({ name: "", quantity: "1" })
        }
    }

    footer: [
        AppButton { text: "Hủy"; kind: "outline"; onClicked: root.close() },
        AppButton {
            objectName: "eventSubmit"
            text: root.editing ? "Lưu thay đổi" : "Tạo lịch giải"
            icon: root.editing ? "check" : "plus"
            busy: Backend.busy
            enabled: !Backend.uploadingCover
            onClicked: root.submit()
        }
    ]
}
