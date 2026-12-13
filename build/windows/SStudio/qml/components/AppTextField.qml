import QtQuick
import QtQuick.Controls.Basic
import SStudio

// Ô nhập nền trắng viền mảnh, có nhãn phía trên và icon tùy chọn bên trái.
Column {
    id: root
    property string label
    property alias text: field.text
    property alias placeholder: field.placeholderText
    property alias echoMode: field.echoMode
    property alias readOnly: field.readOnly
    property alias inputMethodHints: field.inputMethodHints
    property alias maximumLength: field.maximumLength
    property alias field: field
    property string icon
    property real fieldHeight: 40
    signal accepted()
    signal edited()

    spacing: 6

    Text {
        visible: root.label !== ""
        text: root.label
        color: Theme.textSoft
        font.pixelSize: 13
        font.weight: Font.Medium
    }

    TextField {
        id: field
        width: root.width
        height: root.fieldHeight
        leftPadding: root.icon !== "" ? 42 : 14
        rightPadding: 14
        topPadding: 0
        bottomPadding: 0
        verticalAlignment: TextInput.AlignVCenter
        color: Theme.text
        placeholderTextColor: Theme.textMuted
        selectionColor: Theme.primary
        selectedTextColor: Theme.textOnPrimary
        font.family: Theme.fontFamily
        font.pixelSize: 15
        selectByMouse: true
        opacity: readOnly ? 0.6 : 1
        onAccepted: root.accepted()
        onTextEdited: root.edited()

        background: Rectangle {
            radius: 10
            color: Theme.fieldFill
            border.color: field.activeFocus ? Theme.primary : Theme.fieldBorder
            border.width: field.activeFocus ? 1.5 : 1
        }

        Icon {
            visible: root.icon !== ""
            name: root.icon
            size: 20
            x: 13
            anchors.verticalCenter: parent.verticalCenter
            color: Theme.textMuted
        }
    }
}
