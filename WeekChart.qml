import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// WeekChart — self-contained weekly overview (Sun–Sat) with a basis
// switch: FOCUSED (seconds attributed to the focused app) or OVERALL
// (all screen-on time, including time with no app attributed).
// Data contract: `tracker.py apps-week <offset>` prints
// {"week_label": str, "days": [{"date", "label", "total": focused_sec,
// "day_total": screen_on_sec, "unattributed": sec, "apps": [...]} x7],
// "week_total": focused_sec, "week_share": float}. Offset 0 = current week.
Column {
  id: root
  width: parent.width
  spacing: Style.space(8)

  // ── In: theming from host panel ─────────────────────────────────
  property color foreground: Commons.Color.foreground
  property string fontFamily: Style.font.family

  // "focused" | "overall" — owned by the host panel so it survives view
  // switches (this component is recreated by a Loader each time).
  property string basis: "focused"
  property bool canInspectApps: true

  // ── State ───────────────────────────────────────────────────────
  property int weekOffset: 0
  property string weekLabel: ""
  property var days: []
  property int weekTotal: 0
  property real weekShare: 0
  property string selectedDate: ""

  signal daySelected(string dateStr, var dayData)
  signal inspectRequested()

  readonly property string todayStr: {
    var d = new Date()
    var mo = d.getMonth() + 1
    var dy = d.getDate()
    return d.getFullYear() + "-" + (mo < 10 ? "0" + mo : "" + mo) + "-" + (dy < 10 ? "0" + dy : "" + dy)
  }

  readonly property bool overall: basis === "overall"

  // Value for a day under the active basis.
  function dayValue(day) {
    if (!day) return 0
    return root.overall ? (day.day_total || 0) : (day.total || 0)
  }

  readonly property int focusedTotal: {
    var t = 0
    if (root.days) {
      for (var i = 0; i < root.days.length; i++)
        t += (root.days[i].total || 0)
    }
    return t
  }

  readonly property int overallTotal: {
    var t = 0
    if (root.days) {
      for (var i = 0; i < root.days.length; i++)
        t += (root.days[i].day_total || 0)
    }
    return t
  }

  readonly property int basisTotal: root.overall ? root.overallTotal : root.focusedTotal

  // Focused view compares app-attributed time against overall screen-on time
  // for the week; Overall view shows share of the 168h week.
  readonly property real basisShare: root.overall
    ? Math.round(1000 * root.overallTotal / (7 * 24 * 3600)) / 10
    : (root.overallTotal > 0 ? Math.min(100, Math.round(1000 * root.focusedTotal / root.overallTotal) / 10) : 0)

  // Bar denominator: the busiest day on the active basis, floor 1h.
  readonly property int maxDayTotal: {
    var m = 0
    if (root.days) {
      for (var i = 0; i < root.days.length; i++) {
        var t = root.dayValue(root.days[i])
        if (t > m) m = t
      }
    }
    return Math.max(3600, m)
  }

  readonly property real axisW: Style.space(56)
  readonly property real barsW: Math.max(1, width - root.axisW)

  function formatTime(sec) {
    var s = Math.floor(sec || 0)
    if (s <= 0)
      return "0m"
    if (s < 60)
      return s + "s"
    var mins = Math.round(s / 60)
    var h = Math.floor(mins / 60)
    var mm = mins % 60
    if (h > 0)
      return mm > 0 ? h + "h " + mm + "m" : h + "h"
    return mm + "m"
  }

  // Plain hours-and-minutes in every label — "7h 36m", not "7.6h".
  function dayHours(sec) {
    return root.formatTime(sec)
  }

  function refresh() {
    weekProcess.command = ["python3", Qt.resolvedUrl("tracker.py").toString().replace("file://", ""), "apps-week", String(root.weekOffset)]
    if (weekProcess.running)
      weekProcess.running = false
    weekProcess.running = true
  }

  onWeekOffsetChanged: root.refresh()
  Component.onCompleted: root.refresh()

  // ── Header: week navigation + title ───────────────────────────
  Item {
    id: header
    width: parent.width
    height: Math.max(prevButton.height, nextButton.height, titleText.height)

    PanelActionButton {
      id: prevButton
      anchors.left: parent.left
      anchors.verticalCenter: parent.verticalCenter
      // U+F0141 chevron-left / U+F0142 chevron-right (mirrored for RTL).
      iconText: Commons.I18n.rightToLeft ? "󰅂" : "󰅁"
      tooltipText: "Previous week"
      foreground: root.foreground
      fontFamily: root.fontFamily
      onClicked: root.weekOffset--
    }

    PanelActionButton {
      id: nextButton
      anchors.left: prevButton.right
      anchors.verticalCenter: parent.verticalCenter
      iconText: Commons.I18n.rightToLeft ? "󰅁" : "󰅂"
      tooltipText: "Next week"
      foreground: root.foreground
      fontFamily: root.fontFamily
      enabled: root.weekOffset < 0
      onClicked: root.weekOffset++
    }

    Text {
      id: titleText
      anchors.left: nextButton.right
      anchors.leftMargin: Style.space(8)
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      text: root.weekLabel.toUpperCase()
      textFormat: Text.PlainText
      elide: Text.ElideRight
      font.family: root.fontFamily
      font.pixelSize: Style.font.body
      font.bold: true
      color: Qt.darker(root.foreground, 1.2)
    }
  }

  // ── Basis switch + summary ─────────────────────────────────────
  // Plain Item, not a Row: a Row would size itself from the spacer below,
  // which in turn measures the Row — a circular binding that collapsed
  // the whole strip.
  Item {
    width: parent.width
    height: Math.max(basisGroup.implicitHeight, summaryText.height, helpButton.height)

    ButtonGroup {
      id: basisGroup
      anchors.left: parent.left
      anchors.verticalCenter: parent.verticalCenter
      options: [
        { value: "focused", label: "FOCUSED", tooltip: "Seconds attributed to the focused app" },
        { value: "overall", label: "OVERALL", tooltip: "All screen-on time, including time with no app attributed" }
      ]
      value: root.basis
      foreground: root.foreground
      fontFamily: root.fontFamily
      fontSize: Style.font.caption
      focusable: false
      onChanged: function(v) { root.basis = v }
    }

    Text {
      id: summaryText
      anchors.right: helpButton.left
      anchors.rightMargin: Style.space(4)
      anchors.verticalCenter: parent.verticalCenter
      width: Math.max(0, parent.width - basisGroup.width - helpButton.width - Style.space(24))
      horizontalAlignment: Text.AlignRight
      elide: Text.ElideRight
      text: root.overall
        ? (root.formatTime(root.basisTotal) + " · " + root.basisShare + "% of 168h")
        : (root.overallTotal > 0 ? (root.formatTime(root.basisTotal) + " · " + root.basisShare + "% focused") : root.formatTime(root.basisTotal))
      textFormat: Text.PlainText
      font.family: root.fontFamily
      font.pixelSize: Style.font.caption
      color: Qt.darker(root.foreground, 1.5)
    }

    PanelActionButton {
      id: helpButton
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      iconText: "?"
      tooltipText: "Weekly totals, Sunday to Saturday. Focused counts only seconds attributed to the focused app; overall is all screen-on time (display on, session unlocked). Click a bar to select that day, click again for apps."
      foreground: root.foreground
      fontFamily: root.fontFamily
    }
  }

  // ── Bars with a right-hand value axis ─────────────────────────
  Item {
    id: bars
    width: parent.width
    height: Style.space(72)

    Repeater {
      model: 3
      Item {
        required property int index
        width: parent.width
        height: 1
        y: parent.height - parent.height * (index / 2)

        Rectangle {
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.verticalCenter: parent.verticalCenter
          height: 1
          color: Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, index === 0 ? 0.22 : 0.10)
        }

        Text {
          anchors.left: parent.left
          anchors.leftMargin: root.barsW + Style.space(6)
          anchors.verticalCenter: parent.verticalCenter
          text: root.dayHours(root.maxDayTotal * (index / 2))
          textFormat: Text.PlainText
          font.family: root.fontFamily
          font.pixelSize: Style.font.caption
          color: Qt.darker(root.foreground, 1.5)
        }
      }
    }

    Row {
      id: barsRow
      width: root.barsW
      height: parent.height
      spacing: Style.space(4)

      Repeater {
        model: root.days

        Item {
          required property var modelData
          width: (parent.width - (6 * Style.space(4))) / 7
          height: parent.height

          readonly property int value: root.dayValue(modelData)
          readonly property string dayDate: modelData.date || ""
          readonly property bool isSelected: root.selectedDate !== "" && root.selectedDate === dayDate

          Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            width: Math.min(parent.width, Style.space(34))
            height: value > 0
              ? Math.max(Style.space(3), Math.round((value / root.maxDayTotal) * parent.height))
              : 1
            color: isSelected
              ? Commons.Color.accent
              : (value > 0 ? root.foreground : Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.12))
            radius: (Style.cornerRadius > 0 && value > 0)
              ? Math.min(Style.space(4), width / 2, height / 2)
              : 0
          }

          PanelToolTip {
            visible: barMouse.containsMouse
            text: (modelData.label || "") + " " + dayDate + " — " + root.formatTime(modelData.total || 0) + " focused, " + root.formatTime(modelData.day_total || 0) + " overall"
            fontFamily: root.fontFamily
          }

          MouseArea {
            id: barMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            // LeftButton (not NoButton): this area is clickable — it emits
            // daySelected. Hover-only areas use Qt.NoButton per the Panel
            // pattern so panel scrolling still works.
            acceptedButtons: Qt.LeftButton
            onClicked: {
              var alreadySelected = isSelected
              root.daySelected(dayDate, modelData)
              if (alreadySelected && root.canInspectApps)
                root.inspectRequested()
            }
          }
        }
      }
    }
  }

  // ── Day labels (today in bold) ──────────────────────────────────
  Row {
    width: root.barsW
    spacing: Style.space(4)

    Repeater {
      model: root.days

      Item {
        required property var modelData
        width: (parent.width - (6 * Style.space(4))) / 7
        height: Style.space(32)

        readonly property bool isToday: (modelData.date || "") === root.todayStr && (modelData.date || "") !== ""

        Column {
          anchors.centerIn: parent
          spacing: 0

          Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: (modelData.label || "").toUpperCase()
            textFormat: Text.PlainText
            font.family: root.fontFamily
            font.pixelSize: Style.font.caption
            font.bold: isToday
            color: Qt.darker(root.foreground, 1.5)
          }

          Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.dayHours(root.dayValue(modelData))
            textFormat: Text.PlainText
            font.family: root.fontFamily
            font.pixelSize: Style.font.caption
            font.bold: isToday
            color: Qt.darker(root.foreground, 1.5)
          }
        }

        MouseArea {
          anchors.fill: parent
          hoverEnabled: true
          acceptedButtons: Qt.NoButton
        }
      }
    }
  }

  Process {
    id: weekProcess
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        try {
          var line = String(text || "").trim()
          if (!line)
            return
          var data = JSON.parse(line)
          root.weekLabel = data.week_label || ""
          root.days = data.days || []
          root.weekTotal = data.week_total || 0
          root.weekShare = data.week_share || 0
        } catch (e) {}
      }
    }
  }
}
