import QtQuick
import QtQuick.Controls.Basic
import SStudio

// Hộp thoại (thẻ trắng) đặt ở lớp phủ chung. Nội dung khai báo trực tiếp bên trong; nút bấm đặt vào `footer`.
Item {
    id: root
    property string title
    property string subtitle
    property real dialogWidth: 480
    property bool opened: false
    property string errorText
    default property alias content: body.data
    property alias footer: footerRow.data
    signal closed()

    function open() {
        errorText = ""
        opened = true
        forceActiveFocus()
    }
    function close() {
        if (!opened)
            return
        opened = false
        closed()
    }

    parent: Theme.overlay
    anchors.fill: parent
    z: 100
    visible: opened
    Keys.onEscapePressed: close()

    Rectangle {
        anchors.fill: parent
        color: Theme.scrim
        opacity: 0.38
    }
    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.AllButtons
        onWheel: wheel => wheel.accepted = true
    }

    GlassPanel {
        id: panel
        anchors.centerIn: parent
        width: Math.min(root.dialogWidth, root.width - 20)
        height: Math.min(root.height - 24, headerBlock.height + body.implicitHeight + footerBlock.height + 48)
        radius: 20
        elevation: 3

        MouseArea { anchors.fill: parent }

        Item {
            id: headerBlock
            x: 22
            y: 18
            width: parent.width - 44
            height: titleColumn.implicitHeight + 12

            Column {
                id: titleColumn
                width: parent.width - 44
                spacing: 3
                Text {
                    width: parent.width
                    text: root.title
                    color: Theme.text
                    font.pixelSize: 20
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                }
                Text {
                    width: parent.width
                    visible: root.subtitle !== ""
                    text: root.subtitle
                    color: Theme.textMuted
                    font.pixelSize: 13
                    wrapMode: Text.WordWrap
                }
            }
            IconButton {
                anchors.right: parent.right
                y: -4
                size: 34
                framed: false
                icon: "x"
                onClicked: root.close()
            }
        }

        Flickable {
            id: scroller
            anchors.top: headerBlock.bottom
            anchors.topMargin: 6
            anchors.bottom: footerBlock.top
            anchors.bottomMargin: 6
            x: 22
            width: parent.width - 44
            contentHeight: body.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: ScrollBar {
                policy: scroller.contentHeight > scroller.height ? ScrollBar.AlwaysOn : ScrollBar.AlwaysOff
                width: 5
                contentItem: Rectangle { radius: 3; color: Theme.scrollbar }
            }

            Column {
                id: body
                width: scroller.width - (scroller.contentHeight > scroller.height ? 10 : 0)
                spacing: 14
            }
        }

        Item {
            id: footerBlock
            x: 22
            width: parent.width - 44
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 18
            height: Math.max(footerRow.implicitHeight, errorLabel.visible ? errorLabel.implicitHeight : 0) + 6

            Text {
                id: errorLabel
                anchors.left: parent.left
                anchors.right: footerRow.left
                anchors.rightMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                visible: root.errorText !== ""
                text: root.errorText
                color: Theme.redText
                font.pixelSize: 13
                wrapMode: Text.WordWrap
            }
            Row {
                id: footerRow
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 10
            }
        }
    }
}
