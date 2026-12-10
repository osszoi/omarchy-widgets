import QtQuick
import QtQuick.Shapes
import "../lib/data.js" as Data

// room as a filled staircase, target dashed, boiler on as bands behind. series is what Data.heatChart gives
Item {
  id: chart

  property var series: null
  property var theme
  readonly property bool empty: !series || series.room.length === 0
  readonly property real plotHeight: height - 14
  readonly property var room: empty ? [] : line(series.room[0])
  readonly property var target: empty ? [] : series.target.map(function(piece) { return line(piece) })

  function xAt(t) {
    return (t - series.from) / (series.to - series.from) * width
  }

  function yAt(v) {
    return plotHeight - 2 - (v - series.lo) / (series.hi - series.lo) * (plotHeight - 10)
  }

  function line(points) {
    return points.map(function(p) { return Qt.point(chart.xAt(p.t), chart.yAt(p.v)) })
  }

  Repeater {
    model: chart.empty ? [] : chart.series.bands

    Rectangle {
      required property var modelData
      x: chart.xAt(modelData.from)
      width: Math.max(2, chart.xAt(modelData.to) - x)
      height: chart.plotHeight
      radius: 3
      color: Qt.rgba(1, 0.62, 0.04, 0.22)
    }
  }

  Repeater {
    model: chart.empty ? [] : Data.ticks(chart.series.from, chart.series.to, 6)

    Item {
      required property var modelData
      x: chart.xAt(modelData)
      height: chart.height

      Rectangle { width: 1; height: chart.plotHeight; color: Qt.rgba(1, 1, 1, 0.08) }
      Label {
        // the right edge belongs to the degree labels
        visible: parent.x > 14 && parent.x < chart.width - 26
        anchors.horizontalCenter: parent.left
        anchors.bottom: parent.bottom
        anchors.bottomMargin: -1
        text: Data.hhmm(new Date(parent.modelData))
        tone: 2
        font.pixelSize: 10
      }
    }
  }

  Shape {
    anchors.fill: parent
    visible: !chart.empty
    preferredRendererType: Shape.CurveRenderer

    ShapePath {
      strokeWidth: -1
      fillColor: Qt.rgba(1, 1, 1, 0.12)
      PathPolyline {
        path: chart.room.length === 0 ? [] : chart.room.concat([Qt.point(chart.room[chart.room.length - 1].x, chart.plotHeight), Qt.point(chart.room[0].x, chart.plotHeight)])
      }
    }

    ShapePath {
      strokeWidth: 1.6
      strokeColor: "#ffffff"
      fillColor: "transparent"
      joinStyle: ShapePath.RoundJoin
      PathPolyline { path: chart.room }
    }

    ShapePath {
      strokeWidth: 1.4
      strokeColor: chart.theme.yellow
      fillColor: "transparent"
      strokeStyle: ShapePath.DashLine
      dashPattern: [3, 2.2]
      PathMultiline { paths: chart.target }
    }
  }

  Label {
    visible: !chart.empty
    anchors.right: parent.right
    y: chart.empty ? 0 : chart.yAt(chart.series.hi) - 2
    text: chart.empty ? "" : chart.series.hi + "°"
    tone: 2
    font.pixelSize: 10
  }

  Label {
    visible: !chart.empty
    anchors.right: parent.right
    y: chart.empty ? 0 : chart.yAt(chart.series.lo) - height - 1
    text: chart.empty ? "" : chart.series.lo + "°"
    tone: 2
    font.pixelSize: 10
  }

  Label {
    visible: chart.empty
    anchors.centerIn: parent
    text: chart.series ? "No history yet" : ""
    tone: 2
    font.pixelSize: 11
  }
}
