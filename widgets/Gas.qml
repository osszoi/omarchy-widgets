import QtQuick
import "../lib/data.js" as Data

// What gas costs, from Home Assistant. Which entities, in the layout's cfg: today (a sensor that starts from zero
// every midnight, its history also draws the last 7 days at 2x1), and optionally month and forecast
Item {
  id: widget

  property var host
  readonly property var options: host.options
  readonly property string today: Data.entityId(options.today)
  readonly property string month: Data.entityId(options.month)
  readonly property string forecast: Data.entityId(options.forecast)
  readonly property bool wide: host.cols > 1
  readonly property var answer: hass.result || ({})
  readonly property var now: reading(answer.today)
  readonly property string notice: today === "" ? "Pick what to show: add today to this widget's cfg in\n~/.config/omarchy-widgets/layout.json"
    : hass.notice

  // the days before today never change, so their history is asked for once a day
  property var rows: []
  property date rowsAt: new Date(0)
  readonly property var days: Data.perDay(rows, rows.length > 0 ? rowsAt : new Date(), 7, now)
  readonly property real most: Math.max.apply(null, days.map(function(d) { return d.value || 0 }))

  function reading(entry) {
    return entry ? Data.num(entry.s) : null
  }

  function money(entry) {
    return Data.amount(reading(entry), entry ? entry.u : "")
  }

  function loadDays() {
    var at = new Date()
    if (at.toDateString() === widget.rowsAt.toDateString()) return
    var from = new Date(at.getFullYear(), at.getMonth(), at.getDate() - 6)
    hass.get("/api/history/period/" + from.toISOString() + "?end_time=" + at.toISOString()
      + "&filter_entity_id=" + widget.today + "&minimal_response&no_attributes", function(answer) {
      widget.rows = Data.historyOf(answer, widget.today)
      widget.rowsAt = at
    })
  }

  onTodayChanged: { rows = []; rowsAt = new Date(0) }

  Hass {
    id: hass
    live: widget.host.live
    every: 30000
    template: {
      var entry = function(key, id) {
        return id === "" ? "\"" + key + "\":null"
          : "\"" + key + "\":{\"s\":{{ states('" + id + "')|tojson }},\"u\":{{ (state_attr('" + id + "','unit_of_measurement') or '')|tojson }}}"
      }
      return widget.today === "" ? "" : "{" + [entry("today", widget.today), entry("month", widget.month), entry("forecast", widget.forecast)].join(",") + "}"
    }
  }

  Timer {
    interval: 60000
    repeat: true
    running: widget.host.live && widget.wide && widget.today !== "" && hass.token !== ""
    triggeredOnStart: true
    onTriggered: widget.loadDays()
  }

  Item {
    id: left
    visible: widget.notice === ""
    width: widget.wide ? (parent.width - 16) / 2 : parent.width
    height: parent.height

    Label { text: "Gas"; caps: true; tone: 1; font.pixelSize: 11 }

    Label {
      id: big
      anchors.top: parent.top
      anchors.topMargin: 21
      width: parent.width
      text: widget.money(widget.answer.today)
      font.pixelSize: 30
      font.weight: Font.DemiBold
      font.letterSpacing: -0.6
      fontSizeMode: Text.HorizontalFit
      minimumPixelSize: 20
    }

    Label { anchors.top: big.bottom; anchors.topMargin: 1; text: "today"; tone: 1; font.pixelSize: 11 }

    Column {
      anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
      spacing: 3

      component Line: Item {
        property string name: ""
        property string value: ""
        property int tone: 1
        width: parent.width
        height: 14
        Label { text: parent.name; tone: parent.tone; font.pixelSize: 11 }
        Label { anchors.right: parent.right; text: parent.value; tone: parent.tone; font.pixelSize: 11 }
      }

      Line { visible: widget.month !== ""; name: "Month"; value: widget.money(widget.answer.month) }
      Line { visible: widget.forecast !== ""; name: "Forecast"; value: widget.money(widget.answer.forecast); tone: 2 }
    }
  }

  Item {
    visible: widget.wide && widget.notice === ""
    anchors { left: left.right; leftMargin: 16; right: parent.right; top: parent.top; bottom: parent.bottom }

    Label { text: "Per day"; caps: true; tone: 1; font.pixelSize: 11 }
    Label {
      anchors.right: parent.right
      visible: widget.most > 0
      text: "max " + Data.amount(widget.most, widget.answer.today ? widget.answer.today.u : "")
      tone: 2
      font.pixelSize: 11
    }

    Row {
      id: bars
      anchors { left: parent.left; right: parent.right; top: parent.top; topMargin: 22; bottom: parent.bottom }
      spacing: 4

      Repeater {
        model: widget.days

        Item {
          required property var modelData
          required property int index
          readonly property bool last: index === widget.days.length - 1
          width: (bars.width - bars.spacing * (widget.days.length - 1)) / widget.days.length
          height: bars.height

          Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: day.top
            anchors.bottomMargin: 5
            width: 14
            height: parent.modelData.value === null || widget.most <= 0 ? 4 : Math.max(4, parent.modelData.value / widget.most * (parent.height - 20))
            radius: 5
            color: parent.modelData.value === null ? Qt.rgba(1, 1, 1, 0.16) : parent.last ? widget.host.theme.teal : Qt.rgba(0.39, 0.82, 1, 0.45)
            Behavior on height { NumberAnimation { duration: 420; easing.type: Easing.OutCubic } }
          }

          Label {
            id: day
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            text: parent.modelData.label
            tone: parent.last ? 1 : 2
            font.pixelSize: 10
          }
        }
      }
    }
  }

  Column {
    visible: widget.notice !== ""
    width: parent.width
    spacing: 10

    Label { text: "Gas"; caps: true; tone: 1; font.pixelSize: 11 }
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
