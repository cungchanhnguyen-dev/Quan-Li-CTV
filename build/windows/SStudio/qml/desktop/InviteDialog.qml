import QtQuick
import SStudio

// Chọn CTV và vị trí để gửi lời mời cho một giải. Cảnh báo CTV bị trùng lịch với giải khác.
ModalDialog {
    id: root
    objectName: "inviteDialog"
    property string eventId
    property var event: ({})
    property var candidates: []
    // { ctvId: tên vị trí } cho các CTV đang được tick
    property var picks: ({})
    readonly property int pickCount: Object.keys(picks).length
    readonly property var positionNames: (event.positions || []).map(p => p.name)

    function openFor(id, preselectCtvId) {
        eventId = id
        event = Backend.eventById(id)
        candidates = Backend.inviteCandidates(id)
        const initial = {}
        for (let i = 0; i < candidates.length; ++i) {
            const c = candidates[i]
            if (c.id === preselectCtvId && selectable(c))
                initial[c.id] = c.suggestedPosition
        }
        picks = initial
        open()
    }
    function selectable(candidate) {
        return candidate.currentStatus === "none" || candidate.currentStatus === "declined"
    }
    function toggle(candidate) {
        const next = Object.assign({}, picks)
        if (next[candidate.id] !== undefined)
            delete next[candidate.id]
        else
            next[candidate.id] = candidate.suggestedPosition
        picks = next
    }
    function setPosition(ctvId, position) {
        const next = Object.assign({}, picks)
        next[ctvId] = position
        picks = next
    }
    function submit() {
        errorText = ""
        const list = Object.keys(picks).map(id => ({ ctvId: id, position: picks[id] }))
        Backend.sendInvitations(eventId, list)
    }

    title: "Mời cộng tác viên"
    subtitle: (event.name || "") + " · " + (event.dateText || "") + " " + (event.timeText || "") + " · Cần: " + (event.positionsText || "")
    dialogWidth: 680

    Connections {
        target: Backend
        enabled: root.opened
        function onActionFinished(action, ok, message) {
            if (action !== "sendInvitations")
                return
            if (ok)
                root.close()
            else
                root.errorText = message
        }
    }

    StateView {
        width: parent.width
        height: 150
        visible: root.candidates.length === 0
        kind: "empty"
        icon: "users"
        title: "Chưa có CTV đang hoạt động"
        message: "Thêm CTV trong trang Quản lý CTV trước khi gửi lời mời."
    }

    Column {
        width: parent.width
        spacing: 6

        Repeater {
            model: root.candidates
            delegate: Rectangle {
                id: entry
                required property var modelData
                readonly property bool canPick: root.selectable(modelData)
                readonly property bool picked: root.picks[modelData.id] !== undefined
                width: parent.width
                height: modelData.conflictText !== "" ? 82 : 58
                radius: 12
                color: picked ? Theme.hoverFill : Theme.glassFillLight
                border.color: picked ? Theme.primary : Theme.glassBorder
                border.width: 1
                opacity: canPick ? 1 : 0.6

                MouseArea {
                    anchors.fill: parent
                    enabled: entry.canPick
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.toggle(entry.modelData)
                }

                Rectangle {
                    x: 14
                    y: 19
                    width: 20
                    height: 20
                    radius: 6
                    color: entry.picked ? Theme.primary : Theme.fieldFill
                    border.color: entry.picked ? Theme.primary : Theme.textMuted
                    border.width: 1.5
                    Icon { anchors.centerIn: parent; visible: entry.picked; name: "check"; size: 14; strokeWidth: 3; color: Theme.textOnPrimary }
                }
                Avatar { x: 46; y: 10; size: 38; name: entry.modelData.fullName; source: entry.modelData.avatarUrl }
                Column {
                    x: 96
                    y: 10
                    width: parent.width - 96 - 260
                    spacing: 1
                    Text {
                        width: parent.width
                        text: entry.modelData.fullName
                        color: Theme.text
                        font.pixelSize: 15
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                    }
                    Text {
                        width: parent.width
                        text: entry.modelData.specialty || "Chưa có chuyên môn"
                        color: Theme.textMuted
                        font.pixelSize: 13
                        elide: Text.ElideRight
                    }
                }

                StatusBadge {
                    visible: entry.modelData.currentStatus !== "none" && !entry.picked
                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    y: 14
                    fontSize: 12
                    statusKey: entry.modelData.currentStatus
                    text: entry.modelData.currentStatus === "declined" ? "Đã từ chối · có thể mời lại" : entry.modelData.currentStatusText
                }
                SelectField {
                    visible: entry.picked
                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    y: 10
                    width: 236
                    fieldHeight: 38
                    placeholder: "Chọn vị trí"
                    options: root.positionNames
                    value: root.picks[entry.modelData.id] || ""
                    onActivated: v => root.setPosition(entry.modelData.id, v)
                }

                Row {
                    visible: entry.modelData.conflictText !== ""
                    x: 46
                    y: 56
                    spacing: 7
                    Icon { name: "triangle-alert"; size: 15; color: Theme.amber; anchors.verticalCenter: parent.verticalCenter }
                    Text {
                        width: entry.width - 80
                        text: entry.modelData.conflictText
                        color: Theme.amberText
                        font.pixelSize: 12
                        elide: Text.ElideRight
                    }
                }
            }
        }
    }

    footer: [
        AppButton { text: "Hủy"; kind: "outline"; onClicked: root.close() },
        AppButton {
            objectName: "inviteSubmit"
            text: root.pickCount > 0 ? "Gửi " + root.pickCount + " lời mời" : "Gửi lời mời"
            icon: "send"
            enabled: root.pickCount > 0
            busy: Backend.busy
            onClicked: root.submit()
        }
    ]
}
