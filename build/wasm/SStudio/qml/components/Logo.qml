import QtQuick
import QtQuick.Shapes
import SStudio

// Nhận diện thương hiệu: ô vuông bo góc xanh dương chứa chữ S trắng dạng dải ruy băng + tên và dòng phụ.
Row {
    id: root
    property real markHeight: 37
    property real fontSize: 24
    property bool showText: true
    property string subtitle
    spacing: markHeight * 0.28

    Rectangle {
        width: root.markHeight
        height: root.markHeight
        radius: width * 0.28
        anchors.verticalCenter: parent.verticalCenter
        gradient: Gradient {
            GradientStop { position: 0.0; color: Theme.primaryBright }
            GradientStop { position: 1.0; color: Theme.primary }
        }

        Shape {
            width: 28
            height: 36
            scale: root.markHeight * 0.58 / 36
            transformOrigin: Item.TopLeft
            x: (parent.width - width * scale) / 2
            y: (parent.height - height * scale) / 2
            preferredRendererType: Shape.CurveRenderer

            // Nửa dưới (trắng hơi trong)
            ShapePath {
                strokeColor: "transparent"
                fillColor: "#d4ffffff"
                PathSvg { path: "M2 27 C2 27 4 28 9 28 C14 28 16 26.5 16 24.5 C16 22.5 14.5 21.5 11 20.5 L19 16.5 C23.5 18 26 20.5 26 25 C26 31.5 20.5 36 12 36 C6 36 2 34.5 2 34.5 Z" }
            }
            // Nửa trên (trắng)
            ShapePath {
                strokeColor: "transparent"
                fillColor: "#ffffff"
                PathSvg { path: "M26 9 C26 9 24 8 19 8 C14 8 12 9.5 12 11.5 C12 13.5 13.5 14.5 17 15.5 L9 19.5 C4.5 18 2 15.5 2 11 C2 4.5 7.5 0 16 0 C22 0 26 1.5 26 1.5 Z" }
            }
        }
    }

    Column {
        visible: root.showText
        anchors.verticalCenter: parent.verticalCenter
        Text {
            text: Theme.appName
            color: Theme.text
            font.family: Theme.fontFamily
            font.pixelSize: root.fontSize
            font.weight: Font.Bold
        }
        Text {
            visible: root.subtitle !== ""
            text: root.subtitle
            color: Theme.textMuted
            font.family: Theme.fontFamily
            font.pixelSize: root.fontSize * 0.55
        }
    }
}
