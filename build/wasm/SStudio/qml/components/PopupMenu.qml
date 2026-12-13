import QtQuick
import SStudio

// Menu ngữ cảnh (nút ba chấm, menu tài khoản). Tự định vị theo item gọi và nằm trong lớp phủ chung.
Item {
    id: root
    // [{ key, text, icon, danger }]
    property var entries: []
    property real menuWidth: 220
    signal triggered(string key)

    property real px: 0
    property real py: 0

    function openAt(anchor) {
        const p = anchor.mapToItem(Theme.overlay, 0, anchor.height + 4)
        const h = entries.length * 40 + 12
        px = Math.max(8, Math.min(p.x + anchor.width - menuWidth, Theme.overlay.width - menuWidth - 8))
        py = p.y + h > Theme.overlay.height - 8 ? p.y - h - anchor.height - 8 : p.y
        visible = true
    }
    function close() { visible = false }

    parent: Theme.overlay
    anchors.fill: parent
    z: 300
    visible: false

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        onClicked: root.close()
        onWheel: wheel => wheel.accepted = true
    }

    GlassPanel {
        x: root.px
        y: root.py
        width: root.menuWidth
        height: root.entries.length * 40 + 12
        radius: 12
        elevation: 3
        borderColor: Theme.glassBorderBright

        Column {
            x: 6
            y: 6
            width: parent.width - 12
            Repeater {
                model: root.entries
                delegate: Rectangle {
                    id: entry
                    required property var modelData
                    width: parent.width
                    height: 40
                    radius: 8
                    color: entryArea.containsMouse ? (modelData.danger ? Theme.redBadge : Theme.hoverFill) : "transparent"
                    readonly property color tone: modelData.danger ? Theme.redText : Theme.text

                    Icon {
                        x: 10
                        anchors.verticalCenter: parent.verticalCenter
                        name: entry.modelData.icon || ""
                        size: 18
                        color: entry.tone
                    }
                    Text {
                        x: 38
                        width: parent.width - 46
                        anchors.verticalCenter: parent.verticalCenter
                        text: entry.modelData.text
                        color: entry.tone
                        font.pixelSize: 14
                        elide: Text.ElideRight
                    }
                    MouseArea {
                        id: entryArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.close()
                            root.triggered(entry.modelData.key)
                        }
                    }
                }
            }
        }
    }
}
