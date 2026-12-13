import QtQuick
import QtQuick.Controls.Basic
import SStudio

// Bảng dữ liệu đơn giản cho các trang Lịch giải / Công việc / Báo cáo.
// columns: [{ title, key, flex, type }] với type: "text" (mặc định) | "strong" | "badge" | "button" | "number"
//          | "tag" (giá trị là { text, tone } với tone: green | amber | red | blue | grey)
Item {
    id: root
    property var columns: []
    property var model
    // Vị trí cuộn, để nơi dùng giữ nguyên chỗ đang xem khi nạp lại dữ liệu.
    property alias contentY: list.contentY
    readonly property real maxContentY: Math.max(0, list.contentHeight - list.height)
    property string emptyTitle: "Chưa có dữ liệu"
    property string emptyIcon: "inbox"
    property real rowHeight: dense ? 44 : 48
    property bool dense: false   // bảng nhiều cột: chữ nhỏ hơn, dòng thấp hơn
    signal rowClicked(var record)
    signal buttonClicked(var record, string key)

    readonly property real totalFlex: columns.reduce((sum, c) => sum + (c.flex || 1), 0)
    function columnX(index) {
        let x = 14
        for (let i = 0; i < index; ++i)
            x += (width - 28) * (columns[i].flex || 1) / totalFlex
        return x
    }
    function columnWidth(index) {
        return (width - 28) * (columns[index].flex || 1) / totalFlex
    }

    Rectangle {
        id: header
        width: parent.width
        height: 36
        radius: 10
        color: Theme.headerFill
        Repeater {
            model: root.columns
            delegate: Text {
                required property int index
                required property var modelData
                x: root.columnX(index)
                width: root.columnWidth(index) - 10
                anchors.verticalCenter: parent.verticalCenter
                text: modelData.title
                color: Theme.textSoft
                font.pixelSize: root.dense ? 13 : 14
                font.weight: Font.Medium
                elide: Text.ElideRight
                horizontalAlignment: modelData.type === "number" ? Text.AlignHCenter : Text.AlignLeft
            }
        }
    }

    ListView {
        id: list
        anchors.top: header.bottom
        anchors.topMargin: 2
        anchors.bottom: parent.bottom
        width: parent.width
        clip: true
        model: root.model
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: ScrollBar {
            policy: list.contentHeight > list.height ? ScrollBar.AlwaysOn : ScrollBar.AlwaysOff
            width: 6
            contentItem: Rectangle { radius: 3; color: Theme.scrollbar; opacity: 0.8 }
        }

        delegate: Item {
            id: rowItem
            required property int index
            required property var model
            // Model C++ cho các role trực tiếp; mảng JS cho đối tượng trong modelData.
            readonly property var record: model.modelData !== undefined ? model.modelData : model
            width: list.width
            height: root.rowHeight

            Rectangle {
                anchors.fill: parent
                anchors.topMargin: 2
                anchors.bottomMargin: 2
                radius: 10
                color: Theme.hoverFill
                visible: rowArea.containsMouse
            }
            MouseArea {
                id: rowArea
                anchors.fill: parent
                hoverEnabled: true
                onClicked: root.rowClicked(rowItem.record)
            }

            Repeater {
                model: root.columns
                delegate: Loader {
                    id: cell
                    required property int index
                    required property var modelData
                    readonly property var value: rowItem.record[modelData.key]
                    x: root.columnX(index)
                    width: root.columnWidth(index) - 10
                    anchors.verticalCenter: parent.verticalCenter
                    sourceComponent: modelData.type === "badge" ? badgeCell
                                     : modelData.type === "button" ? buttonCell : modelData.type === "tag" ? tagCell : textCell

                    Component {
                        id: textCell
                        Text {
                            text: cell.value === undefined || cell.value === "" ? "—" : cell.value
                            color: cell.modelData.type === "strong" ? Theme.text : Theme.textSoft
                            font.pixelSize: root.dense ? 13 : (cell.modelData.type === "strong" ? 16 : 15)
                            font.weight: cell.modelData.type === "strong" ? Font.DemiBold : Font.Normal
                            elide: Text.ElideRight
                            horizontalAlignment: cell.modelData.type === "number" ? Text.AlignHCenter : Text.AlignLeft
                        }
                    }
                    Component {
                        id: badgeCell
                        Item {
                            implicitHeight: badge.implicitHeight
                            StatusBadge { id: badge; statusKey: cell.value || "none"; fontSize: 12 }
                        }
                    }
                    Component {
                        id: tagCell
                        Item {
                            readonly property var look: {
                                switch (cell.value ? cell.value.tone : "") {
                                case "green": return { bg: Theme.greenBadge, fg: Theme.greenText }
                                case "amber": return { bg: Theme.amberBadge, fg: Theme.amberText }
                                case "red": return { bg: Theme.redBadge, fg: Theme.redText }
                                case "blue": return { bg: Theme.chipFill, fg: Theme.primary }
                                default: return { bg: Theme.greyBadge, fg: Theme.textSoft }
                                }
                            }
                            implicitHeight: 26
                            Rectangle {
                                visible: tagText.text !== ""
                                width: Math.min(tagText.implicitWidth + 16, parent.width)
                                height: 26
                                radius: 13
                                color: parent.look.bg
                                Text {
                                    id: tagText
                                    x: 8
                                    width: parent.width - 16
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: cell.value ? cell.value.text : ""
                                    color: parent.parent.look.fg
                                    font.pixelSize: 12
                                    font.weight: Font.DemiBold
                                    elide: Text.ElideRight
                                }
                            }
                        }
                    }
                    Component {
                        id: buttonCell
                        Item {
                            implicitHeight: 32
                            AppButton {
                                implicitHeight: 32
                                fontSize: 13
                                horizontalPadding: 12
                                kind: cell.modelData.buttonKind || "outline"
                                text: cell.modelData.buttonText || ""
                                icon: cell.modelData.buttonIcon || ""
                                onClicked: root.buttonClicked(rowItem.record, cell.modelData.key)
                            }
                        }
                    }
                }
            }

            Rectangle {
                visible: rowItem.index < list.count - 1
                x: 14
                width: parent.width - 28
                height: 1
                anchors.bottom: parent.bottom
                color: Theme.divider
                opacity: 0.8
            }
        }
    }

    StateView {
        anchors.fill: list
        visible: list.count === 0
        compact: true
        kind: "empty"
        icon: root.emptyIcon
        title: root.emptyTitle
    }
}
