import QtQuick
import SStudio

// Trang "Quản lý CTV": bộ đếm và danh sách CTV; trạng thái lời mời tính theo giải chọn ở thanh công cụ của bảng.
Item {
    id: page
    property var shell
    readonly property string title: "Quản lý cộng tác viên"
    readonly property string subtitle: "Điều phối CTV cho các sự kiện Esports một cách hiệu quả, minh bạch và tập trung."
    readonly property string actionText: "Tạo lịch giải"
    function triggerAction() { shell.openEventForm("") }

    readonly property var event: Backend.selectedEvent
    readonly property bool eventOpen: event.id !== undefined && !event.cancelled && !event.isPast

    // Bộ lọc nằm trong Backend nên còn hiệu lực khi quay lại trang; đồng bộ lại ô tìm kiếm.
    Component.onCompleted: table.searchText = Backend.ctvs.searchText

    Row {
        id: stats
        width: parent.width
        spacing: 19
        readonly property real cardWidth: (width - spacing * 3) / 4
        // Đếm mọi CTV trong danh sách bên dưới (kể cả người đang ngưng hoạt động), để khớp với cột STT.
        StatCard { width: stats.cardWidth; icon: "users"; value: Backend.ctvTotal; label: "CTV"; highlighted: true }
        StatCard { width: stats.cardWidth; icon: "calendar"; value: Backend.statEvents; label: "Lịch giải"; accent: Theme.blue }
        StatCard { width: stats.cardWidth; icon: "circle-check"; value: Backend.statAccepted; label: "Đã xác nhận"; accent: Theme.green }
        StatCard { width: stats.cardWidth; icon: "clock"; value: Backend.statPending; label: "Chờ phản hồi"; accent: Theme.amber }
    }

    // Các giải để chọn: cột Vai trò / Lịch giải / Trạng thái của bảng tính theo giải đang chọn.
    readonly property var eventChoices: {
        Backend.revision
        const out = []
        for (let i = 0; i < Backend.events.count; ++i) {
            const e = Backend.events.get(i)
            out.push({ id: e.id, label: e.name + " · " + e.dateText + (e.cancelled ? " (đã hủy)" : "") })
        }
        return out
    }

    CtvTable {
        id: table
        x: -4
        y: 107
        width: parent.width + 9
        height: Math.max(210, parent.height - y)
        toolbar: [
            Text {
                visible: eventSelect.visible && table.width >= 980
                anchors.verticalCenter: parent.verticalCenter
                text: "Trạng thái theo giải:"
                color: Theme.textMuted
                font.pixelSize: 13
            },
            SelectField {
                id: eventSelect
                objectName: "ctvEventSelect"
                visible: page.eventChoices.length > 0
                width: Math.max(170, Math.min(320, table.width - 810))
                fieldHeight: 38
                dropdownMinWidth: 380
                options: page.eventChoices.map(c => c.label)
                value: {
                    const chosen = page.eventChoices.find(c => c.id === Backend.selectedEventId)
                    return chosen ? chosen.label : ""
                }
                onActivated: v => Backend.selectedEventId = page.eventChoices[options.indexOf(v)].id
            }
        ]
        model: Backend.ctvs
        totalCount: Backend.ctvTotal
        filterActive: Backend.ctvs.specialty !== "" || Backend.ctvs.status !== ""
        onAddRequested: page.shell.openCtvForm(null)
        onFilterRequested: anchor => filterPopover.openAt(anchor)
        onClearFiltersRequested: {
            table.searchText = ""
            Backend.ctvs.specialty = ""
            Backend.ctvs.status = ""
        }
        onRowClicked: row => page.shell.openCtvDetail(row)
        onMenuRequested: (row, anchor) => {
            rowMenu.row = row
            rowMenu.openAt(anchor)
        }
    }

    PopupMenu {
        id: rowMenu
        objectName: "rowMenu"
        property var row: ({})
        menuWidth: 250
        entries: {
            const list = [{ key: "detail", text: "Xem hồ sơ", icon: "eye" }, { key: "edit", text: "Sửa thông tin", icon: "pencil" }]
            if (row.isActive && page.eventOpen) {
                if (row.inviteStatus === "none")
                    list.push({ key: "invite", text: "Mời vào giải đang chọn", icon: "send" })
                else if (row.inviteStatus === "declined")
                    list.push({ key: "invite", text: "Mời lại vào giải này", icon: "send" })
                if (row.inviteStatus !== "none")
                    list.push({ key: "revoke", text: "Thu hồi lời mời", icon: "trash", danger: true })
            }
            list.push(row.isActive ? { key: "deactivate", text: "Ngưng hoạt động", icon: "user-x", danger: true }
                                   : { key: "activate", text: "Kích hoạt lại", icon: "user-check" })
            list.push({ key: "delete", text: "Xóa khỏi danh sách", icon: "trash", danger: true })
            return list
        }
        onTriggered: key => {
            const target = row
            if (key === "detail") {
                page.shell.openCtvDetail(target)
            } else if (key === "edit") {
                page.shell.openCtvForm(target)
            } else if (key === "invite") {
                page.shell.openInvite(page.event.id, target.id)
            } else if (key === "revoke") {
                page.shell.confirm("Thu hồi lời mời", "Thu hồi lời mời của " + target.fullName + " cho giải \"" + page.event.name + "\"?",
                                   "Thu hồi", () => Backend.removeInvitation(target.invitationId))
            } else if (key === "deactivate") {
                page.shell.confirm("Ngưng hoạt động CTV",
                                   target.fullName + " sẽ không đăng nhập được và không nhận lời mời mới. Có thể kích hoạt lại sau.",
                                   "Ngưng hoạt động", () => Backend.setCtvActive(target.id, false))
            } else if (key === "activate") {
                Backend.setCtvActive(target.id, true)
            } else if (key === "delete") {
                page.shell.confirm("Xóa cộng tác viên",
                                   "Xóa hẳn " + target.fullName + " khỏi danh sách? Tài khoản, hồ sơ, ảnh CCCD và mọi lời mời của người này "
                                   + "sẽ bị xóa và KHÔNG khôi phục được. Nếu chỉ muốn tạm ngưng, hãy dùng \"Ngưng hoạt động\".",
                                   "Xóa vĩnh viễn", () => Backend.deleteCtv(target.id))
            }
        }
    }

    // --- Bộ lọc chuyên môn / trạng thái ---
    Item {
        id: filterPopover
        parent: Theme.overlay
        anchors.fill: parent
        z: 250
        visible: false
        property real px: 0
        property real py: 0
        function openAt(anchor) {
            const p = anchor.mapToItem(Theme.overlay, 0, 0)
            px = Math.max(8, p.x + anchor.width - 290)
            py = Math.max(8, p.y - 236)
            visible = true
        }
        readonly property var statusKeys: ["", "pending", "accepted", "declined", "none", "inactive"]

        MouseArea { anchors.fill: parent; onClicked: filterPopover.visible = false; onWheel: wheel => wheel.accepted = true }
        GlassPanel {
            x: filterPopover.px
            y: filterPopover.py
            width: 290
            height: 228
            radius: 14
            elevation: 3
            borderColor: Theme.glassBorderBright
            MouseArea { anchors.fill: parent }

            Column {
                x: 16
                y: 14
                width: parent.width - 32
                spacing: 12
                SelectField {
                    width: parent.width
                    label: "Chuyên môn"
                    options: Backend.specialties
                    emptyOptionText: "Tất cả chuyên môn"
                    value: Backend.ctvs.specialty
                    onActivated: v => Backend.ctvs.specialty = v
                }
                SelectField {
                    width: parent.width
                    label: "Trạng thái (theo giải đang chọn)"
                    options: ["Chờ phản hồi", "Đã đồng ý", "Từ chối", "Chưa mời", "Ngưng hoạt động"]
                    emptyOptionText: "Tất cả trạng thái"
                    value: Backend.ctvs.status === "" ? "" : Theme.statusText(Backend.ctvs.status)
                    onActivated: v => Backend.ctvs.status = filterPopover.statusKeys[v === "" ? 0 : options.indexOf(v) + 1]
                }
                AppButton {
                    width: parent.width
                    implicitHeight: 36
                    fontSize: 14
                    kind: "outline"
                    text: "Xóa bộ lọc"
                    onClicked: {
                        Backend.ctvs.specialty = ""
                        Backend.ctvs.status = ""
                        filterPopover.visible = false
                    }
                }
            }
        }
    }
}
