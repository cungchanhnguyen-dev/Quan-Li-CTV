import QtQuick
import SStudio

// Thông báo ngắn cho kết quả thao tác (thành công / thất bại).
Item {
    id: root
    property real bottomOffset: 28

    function show(message, ok) {
        label.text = message
        box.ok = ok
        box.opacity = 1
        hideTimer.restart()
    }

    anchors.fill: parent
    z: 500

    Rectangle {
        id: box
        property bool ok: true
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: root.bottomOffset
        width: Math.min(row.implicitWidth + 36, parent.width - 24)
        height: Math.max(46, label.implicitHeight + 24)
        radius: 14
        color: ok ? "#f0fbf4" : "#fff3f4"
        border.color: ok ? Theme.green : Theme.red
        border.width: 1
        opacity: 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: 180 } }

        Row {
            id: row
            anchors.centerIn: parent
            spacing: 10
            Icon {
                name: box.ok ? "circle-check" : "circle-x"
                size: 20
                color: box.ok ? Theme.green : Theme.red
                anchors.verticalCenter: parent.verticalCenter
            }
            Text {
                id: label
                width: Math.min(implicitWidth, root.width - 90)
                color: Theme.text
                font.pixelSize: 14
                wrapMode: Text.WordWrap
                anchors.verticalCenter: parent.verticalCenter
            }
        }
        MouseArea { anchors.fill: parent; onClicked: box.opacity = 0 }
    }

    Timer {
        id: hideTimer
        interval: 3800
        onTriggered: box.opacity = 0
    }
}
