// Ícone de LINHA (mesmos SVGs do protótipo, viewBox 24x24), pintado na cor do tema.
// d = traço (stroke); fill = partes preenchidas. Vários subpaths "M..." por string.
import QtQuick
import QtQuick.Shapes

Item {
    id: g
    property string d: ""
    property string fill: ""
    property color color: "white"
    property real size: 14
    property real stroke: 1.7

    implicitWidth: size
    implicitHeight: size

    Shape {
        width: 24
        height: 24
        scale: g.size / 24
        transformOrigin: Item.TopLeft
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeColor: g.color
            strokeWidth: g.stroke
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            PathSvg { path: g.d }
        }
        ShapePath {
            strokeColor: "transparent"
            strokeWidth: 0
            fillColor: g.fill.length ? g.color : "transparent"
            PathSvg { path: g.fill.length ? g.fill : "M0 0" }
        }
    }
}
