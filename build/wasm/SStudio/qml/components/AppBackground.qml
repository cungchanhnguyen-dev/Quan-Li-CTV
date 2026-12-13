import QtQuick
import QtQuick.Shapes
import SStudio

// Nền sáng xanh nhạt với hai quầng màu rất nhẹ ở góc.
Rectangle {
    id: root
    gradient: Gradient {
        orientation: Gradient.Horizontal
        GradientStop { position: 0.0; color: Theme.bgMid }
        GradientStop { position: 1.0; color: Theme.bgDeep }
    }
    clip: true

    // Quầng sáng: hình tròn gradient xuyên tâm.
    component Glow: Shape {
        id: glow
        property color tint: "#bcd2ff"
        property real strength: 0.55
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: "transparent"
            fillGradient: RadialGradient {
                centerX: glow.width / 2; centerY: glow.height / 2
                focalX: centerX; focalY: centerY
                centerRadius: glow.width / 2
                GradientStop { position: 0.0; color: Qt.rgba(glow.tint.r, glow.tint.g, glow.tint.b, glow.strength) }
                GradientStop { position: 1.0; color: Qt.rgba(glow.tint.r, glow.tint.g, glow.tint.b, 0) }
            }
            PathAngleArc {
                centerX: glow.width / 2; centerY: glow.height / 2
                radiusX: glow.width / 2; radiusY: glow.height / 2
                startAngle: 0; sweepAngle: 360
            }
        }
    }

    Glow { width: root.width * 0.75; height: width; x: root.width * 0.62; y: -height * 0.45 }
    Glow { width: root.width * 0.6; height: width; x: -width * 0.45; y: root.height - height * 0.5; tint: "#c4e6ff"; strength: 0.5 }
}
