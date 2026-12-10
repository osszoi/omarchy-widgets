import QtQuick
import "../lib/data.js" as Data

// A thermostat from Home Assistant. Which entities, in the layout's cfg: climate, and optionally boiler (a binary
// sensor that is on while it burns, else hvac_action), hours (heating hours today) and status (a Jinja template
// Home Assistant renders into one line, e.g. "Minimum until 19:00")
Item {
  id: widget

  property var host
  readonly property var options: host.options
  readonly property string climate: Data.entityId(options.climate)
  readonly property string boiler: Data.entityId(options.boiler)
  readonly property string hours: Data.entityId(options.hours)
  readonly property string status: typeof options.status === "string" ? options.status : ""
  readonly property bool wide: host.cols > 1
  readonly property bool tall: host.rows > 1
  readonly property var view: Data.heating(hass.result)
  readonly property string notice: climate === "" ? "Pick a thermostat: add climate to this widget's cfg in\n~/.config/omarchy-widgets/layout.json"
    : hass.notice !== "" ? hass.notice
    : hass.result !== null && !view.found ? "Thermostat unavailable" : ""
  readonly property bool ready: notice === "" && hass.result !== null

  // what -/+ asked for, shown until Home Assistant has had time to answer with it
  property real pending: NaN
  readonly property var target: isNaN(pending) ? view.target : pending

  property var chart: null
  property real chartAt: 0

  readonly property string flame: "M17.66 11.2c-.23-.3-.51-.56-.77-.82-.67-.6-1.43-1.03-2.07-1.66C13.33 7.26 13 4.85 13.95 3c-.95.23-1.78.75-2.49 1.32-2.59 2.08-3.61 5.75-2.39 8.9.04.1.08.2.08.33 0 .22-.15.42-.35.5-.23.1-.47.04-.66-.12a.6.6 0 0 1-.14-.17c-1.13-1.43-1.31-3.48-.55-5.12C5.78 10 4.87 12.3 5 14.47c.06.5.12 1 .29 1.5.14.6.41 1.2.71 1.73 1.08 1.73 2.95 2.97 4.96 3.22 2.14.27 4.43-.12 6.07-1.6 1.83-1.66 2.47-4.32 1.53-6.6l-.13-.26c-.21-.46-.77-1.26-.77-1.26z"

  function degrees(v) {
    return v === null ? "—" : (Math.round(v * 10) / 10) + "°"
  }

  function step(direction) {
    if (widget.target === null) return
    widget.pending = Data.nudge(widget.target, direction, widget.view)
    drop.stop()
    send.restart()
  }

  function loadChart() {
    if (Date.now() - widget.chartAt < 290000) return
    var to = Date.now()
    var from = to - 24 * 3600000
    var ids = [widget.climate].concat(widget.boiler ? [widget.boiler] : []).join(",")
    hass.get("/api/history/period/" + new Date(from).toISOString() + "?end_time=" + new Date(to).toISOString()
      + "&filter_entity_id=" + ids + "&minimal_response", function(answer) {
      widget.chart = Data.heatChart(answer, widget.climate, widget.boiler, from, to)
      widget.chartAt = to
    })
  }

  onClimateChanged: { chart = null; chartAt = 0 }
  onBoilerChanged: { chart = null; chartAt = 0 }

  Hass {
    id: hass
    live: widget.host.live
    every: 10000
    template: {
      var c = widget.climate
      if (c === "") return ""
      var attr = function(name) { return "{{ state_attr('" + c + "','" + name + "')|tojson }}" }
      return "{\"mode\":{{ states('" + c + "')|tojson }},\"room\":" + attr("current_temperature") + ",\"target\":" + attr("temperature")
        + ",\"action\":" + attr("hvac_action") + ",\"min\":" + attr("min_temp") + ",\"max\":" + attr("max_temp") + ",\"step\":" + attr("target_temp_step")
        + ",\"boiler\":" + (widget.boiler ? "{{ states('" + widget.boiler + "')|tojson }}" : "null")
        + ",\"hours\":" + (widget.hours ? "{{ states('" + widget.hours + "')|tojson }}" : "null")
        + ",\"status\":" + (widget.status ? "{% set status %}" + widget.status + "{% endset %}{{ status|trim|tojson }}" : "null") + "}"
    }
  }

  // five quick clicks are one call
  Timer {
    id: send
    interval: 600
    onTriggered: {
      hass.call("climate", "set_temperature", { entity_id: widget.climate, temperature: widget.pending })
      drop.restart()
    }
  }

  // whatever Home Assistant says by now is the target, so a call it refused snaps back
  Timer {
    id: drop
    interval: 4000
    onTriggered: widget.pending = NaN
  }

  Timer {
    interval: 300000
    repeat: true
    running: widget.host.live && widget.tall && widget.wide && widget.climate !== "" && hass.token !== ""
    triggeredOnStart: true
    onTriggered: widget.loadChart()
  }

  component Pill: Rectangle {
    readonly property bool hot: widget.view.heating
    width: pillRow.width + 16
    height: 19
    radius: 10
    color: hot ? Qt.rgba(1, 0.62, 0.04, 0.2) : Qt.rgba(1, 1, 1, 0.1)

    Row {
      id: pillRow
      anchors.centerIn: parent
      spacing: 5
      Rectangle { width: 6; height: 6; radius: 3; anchors.verticalCenter: parent.verticalCenter; color: parent.parent.hot ? widget.host.theme.orange : Qt.rgba(1, 1, 1, 0.4) }
      Label {
        text: parent.parent.hot ? "heating" : widget.view.off ? "off" : "boiler idle"
        color: parent.parent.hot ? "#ffd27a" : Qt.rgba(1, 1, 1, 0.62)
        font.pixelSize: 10
        font.weight: Font.DemiBold
      }
    }
  }

  component Flame: Glyph {
    size: 15
    d: widget.flame
    tone: widget.view.heating ? widget.host.theme.orange : Qt.rgba(1, 1, 1, 0.38)
  }

  component Sign: Rectangle {
    id: sign
    property int direction: 1
    readonly property bool usable: widget.target !== null && !widget.host.editing
    width: 30
    height: 30
    radius: 15
    color: Qt.rgba(1, 1, 1, press.pressed && usable ? 0.24 : 0.12)
    opacity: usable ? 1 : 0.35

    Rectangle { anchors.centerIn: parent; width: 12; height: 2; radius: 1; color: "#ffffff" }
    Rectangle { visible: sign.direction > 0; anchors.centerIn: parent; width: 2; height: 12; radius: 1; color: "#ffffff" }

    MouseArea {
      id: press
      anchors.fill: parent
      anchors.margins: -4
      enabled: sign.usable
      cursorShape: Qt.PointingHandCursor
      onClicked: widget.step(sign.direction)
    }
  }

  Item {
    id: head
    anchors { left: parent.left; right: parent.right; top: parent.top }
    height: widget.tall ? 128 : parent.height
    visible: widget.notice === ""

    Item {
      id: left
      width: widget.wide ? (parent.width - 16) / 2 : parent.width
      height: parent.height

      Label { text: "Heating"; caps: true; tone: 1; font.pixelSize: 11 }
      Flame { visible: !widget.wide; anchors.right: parent.right; y: -2 }

      Label {
        id: room
        anchors.top: parent.top
        anchors.topMargin: 21
        text: widget.ready ? widget.degrees(widget.view.room) : "—"
        font.pixelSize: 30
        font.weight: Font.DemiBold
        font.letterSpacing: -0.6
      }

      Label {
        anchors.top: room.bottom
        anchors.topMargin: 1
        width: parent.width
        tone: 1
        font.pixelSize: 11
        visible: widget.ready
        text: widget.wide ? (widget.view.hours === null ? "" : Data.span(widget.view.hours * 3600) + " on today")
          : widget.target === null ? "off" : "target " + widget.degrees(widget.target)
      }

      Label {
        visible: widget.ready && !widget.wide && widget.view.status !== ""
        anchors { left: parent.left; right: parent.right; bottom: pill.top; bottomMargin: 8 }
        text: widget.view.status
        tone: 2
        font.pixelSize: 11
      }

      Pill { id: pill; visible: widget.ready; anchors.bottom: parent.bottom }
    }

    Item {
      visible: widget.wide
      anchors { left: left.right; leftMargin: 16; right: parent.right; top: parent.top; bottom: parent.bottom }

      Flame { anchors.right: parent.right; y: -2 }

      Label {
        anchors { left: parent.left; right: parent.right; rightMargin: 20 }
        visible: widget.ready
        text: widget.view.status
        font.pixelSize: 13
        font.weight: Font.DemiBold
        wrapMode: Text.WordWrap
        maximumLineCount: 2
        lineHeight: 1.1
      }

      Rectangle {
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        visible: widget.ready
        height: 38
        radius: 19
        color: Qt.rgba(1, 1, 1, 0.1)

        Sign { direction: -1; anchors { left: parent.left; leftMargin: 4; verticalCenter: parent.verticalCenter } }
        Label {
          anchors.centerIn: parent
          text: widget.target === null ? "Off" : widget.target.toFixed(1) + "°"
          font.pixelSize: 15
          font.weight: Font.DemiBold
        }
        Sign { direction: 1; anchors { right: parent.right; rightMargin: 4; verticalCenter: parent.verticalCenter } }
      }
    }
  }

  Item {
    visible: widget.tall && widget.wide && widget.notice === ""
    anchors { left: parent.left; right: parent.right; top: head.bottom; bottom: parent.bottom }

    Rectangle { y: 16; width: parent.width; height: 1; color: widget.host.theme.hair }

    Label { id: last; y: 30; text: "Last 24 h"; caps: true; tone: 1; font.pixelSize: 11 }

    Row {
      anchors.right: parent.right
      anchors.verticalCenter: last.verticalCenter
      spacing: 10

      component Key: Row {
        property string text: ""
        default property alias swatch: mark.data
        spacing: 4
        Item { id: mark; width: 10; height: 8; anchors.verticalCenter: parent.verticalCenter }
        Label { text: parent.text; tone: 2; font.pixelSize: 10 }
      }

      Key { text: "room"; Rectangle { y: 3; width: 10; height: 2; radius: 1; color: "#ffffff" } }
      Key {
        text: "target"
        Rectangle { y: 3; width: 4; height: 2; color: widget.host.theme.yellow }
        Rectangle { x: 6; y: 3; width: 4; height: 2; color: widget.host.theme.yellow }
      }
      Key { text: "boiler"; Rectangle { x: 2; width: 6; height: 8; radius: 2; color: widget.host.theme.orange } }
    }

    HeatChart {
      anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
      height: 120
      series: widget.chart
      theme: widget.host.theme
    }
  }

  Column {
    visible: widget.notice !== ""
    width: parent.width
    spacing: 10

    Label { text: "Heating"; caps: true; tone: 1; font.pixelSize: 11 }
    Label {
      width: parent.width
      text: widget.notice
      tone: 1
      font.pixelSize: 12
      wrapMode: Text.WordWrap
      maximumLineCount: 5
      lineHeight: 1.25
    }
  }
}
