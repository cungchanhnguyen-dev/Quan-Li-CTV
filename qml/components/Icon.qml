import QtQuick
import QtQuick.Shapes
import SStudio

// Icon nét mảnh vẽ bằng vector (bộ Lucide, lưới 24x24), đổi màu và kích thước tự do.
Item {
    id: root
    property string name
    property real size: 22
    property color color: Theme.text
    property real strokeWidth: 2
    property bool filled: false

    implicitWidth: size
    implicitHeight: size

    Shape {
        width: 24
        height: 24
        scale: root.size / 24
        transformOrigin: Item.TopLeft
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeColor: root.color
            strokeWidth: root.strokeWidth
            fillColor: root.filled ? root.color : "transparent"
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            PathSvg { path: Icons.paths[root.name] || "" }
        }
    }
}
