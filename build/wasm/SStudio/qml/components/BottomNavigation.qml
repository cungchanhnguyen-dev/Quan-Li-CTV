import QtQuick
import SStudio

// Thanh điều hướng dưới cùng của app CTV.
Item {
    id: root
    property string current: "home"
    signal navigate(string key)

    readonly property var items: [
        { key: "home", text: "Trang chủ", icon: "house" },
        { key: "schedule", text: "Lịch giải", icon: "calendar" },
        { key: "jobs", text: "Công việc", icon: "clipboard-check" },
        { key: "account", text: "Tài khoản", icon: "user" }
    ]

    implicitHeight: 86

    Rectangle {
        anchors.fill: parent
        anchors.bottomMargin: -24
        radius: 22
        color: Theme.glassFill
        border.color: Theme.glassBorder
        border.width: 1
    }

    Row {
        anchors.fill: parent
        anchors.leftMargin: 4
        anchors.rightMargin: 4

        Repeater {
            model: root.items
            delegate: Item {
                id: tab
                required property var modelData
                readonly property bool selected: root.current === modelData.key
                width: parent.width / root.items.length
                height: parent.height

                Icon {
                    id: tabIcon
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 11
                    readonly property bool solid: tab.selected && tab.modelData.key === "home"
                    name: solid ? "house-filled" : tab.modelData.icon
                    size: 24
                    color: tab.selected ? Theme.primary : Theme.textSoft
                    filled: solid
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 42
                    text: tab.modelData.text
                    color: tab.selected ? Theme.primary : Theme.textSoft
                    font.pixelSize: 11
                    font.weight: tab.selected ? Font.DemiBold : Font.Normal
                }
                MouseArea {
                    anchors.fill: parent
                    onClicked: root.navigate(tab.modelData.key)
                }
            }
        }
    }
}
