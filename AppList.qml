import QtQuick
import Quickshell
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// Self-contained per-app screen-time breakdown list.
// Horizontal rows with a name label, dim track + foreground fill pill bar,
// and a value label; PanelToolTip on row hover; Button for show more/less.
Column {
  id: root
  width: parent.width
  spacing: Style.space(6)

  property string title: ""
  property int totalSeconds: 0
  property int dayTotalSeconds: 0
  property int unattributedSeconds: 0
  property var apps: []
  property color foreground: Commons.Color.foreground
  property string fontFamily: Style.font.family
  property bool showMore: false
  property bool showIcons: true
  property bool canResetToToday: false

  signal resetToToday()

  // Themed-icon lookup copied from the shell kit (NotificationCard /
  // AppLibrary): Quickshell.iconPath resolves a desktop Icon= name to a
  // file/image URL; absolute paths and URLs pass through untouched.
  function iconSource(icon) {
    var value = String(icon || "")
    if (value.length === 0) return ""
    if (value.indexOf("file://") === 0 || value.indexOf("image://") === 0) return value
    if (value.charAt(0) === "/") return "file://" + value
    return Quickshell.iconPath(value, true)
  }

  function formatTime(sec) {
    var s = Math.floor(sec || 0)
    if (s <= 0) return "0m"
    if (s < 60) return s + "s"
    var m = Math.round(s / 60)
    var h = Math.floor(m / 60)
    var mm = m % 60
    if (h > 0) return mm > 0 ? h + "h " + mm + "m" : h + "h"
    return mm + "m"
  }

  // Share basis: the full screen-on day when known (so app rows and
  // the unattributed row share one scale and reconcile), else the
  // focused total.
  readonly property int shareBase: Math.max(1, root.dayTotalSeconds > 0 ? root.dayTotalSeconds : root.totalSeconds)
  readonly property real nameColW: Style.space(96)
  readonly property real valueColW: Style.space(82)

  // Collapsed view shows the first 6 apps plus an aggregated "Other" row
  // summing the rest. `apps` is expected pre-sorted descending by seconds.
  function visibleApps() {
    var list = root.apps || []
    if (root.showMore) return list
    if (list.length <= 6) return list
    var first = list.slice(0, 6)
    var rest = 0
    for (var i = 6; i < list.length; ++i) rest += (list[i].seconds || 0)
    first.push({ name: "Other", seconds: rest })
    return first
  }

  Item {
    width: parent.width
    height: Math.max(headerText.height, helpButton.height, todayButton.visible ? todayButton.height : 0)

    Text {
      id: headerText
      textFormat: Text.PlainText
      anchors.left: parent.left
      anchors.right: todayButton.visible ? todayButton.left : helpButton.left
      anchors.rightMargin: Style.space(8)
      anchors.verticalCenter: parent.verticalCenter
      elide: Text.ElideRight
      text: root.title.length > 0 ? root.title : "Apps"
      font.family: root.fontFamily
      font.pixelSize: Style.font.body
      font.bold: true
      color: Qt.darker(root.foreground, 1.2)
    }

    Button {
      id: todayButton
      visible: root.canResetToToday
      anchors.right: helpButton.left
      anchors.rightMargin: Style.space(4)
      anchors.verticalCenter: parent.verticalCenter
      text: "TODAY"
      tooltipText: "Back to today's apps"
      bordered: true
      foreground: root.foreground
      fontFamily: root.fontFamily
      fontSize: Style.font.caption
      horizontalPadding: Style.spacing.controlGap
      verticalPadding: Style.spacing.labelGap
      onClicked: root.resetToToday()
    }

    PanelActionButton {
      id: helpButton
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      iconText: "?"
      tooltipText: "Top apps by focused time. Focused = seconds attributed to the focused app; overall = all screen-on time. Unattributed time is listed first. Click a day in the weekly chart to inspect it."
      foreground: root.foreground
      fontFamily: root.fontFamily
    }
  }

  // ── FOCUSED vs OVERALL ──────────────────────────────────────────
  // Focused = seconds attributed to the focused app (what the rows
  // below sum to). Overall = all screen-on time (display on, session
  // unlocked). The gap is the UNATTRIBUTED row below.
  Item {
    width: parent.width
    height: Math.max(focusedBlock.height, overallBlock.height)
    visible: root.totalSeconds > 0 || root.dayTotalSeconds > 0

    Column {
      id: focusedBlock
      anchors.left: parent.left
      anchors.verticalCenter: parent.verticalCenter
      spacing: 0

      Text {
        textFormat: Text.PlainText
        text: "FOCUSED"
        font.family: root.fontFamily
        font.pixelSize: Style.font.caption
        font.bold: true
        color: Qt.darker(root.foreground, 1.5)
      }

      Text {
        textFormat: Text.PlainText
        text: root.formatTime(root.totalSeconds)
        font.family: root.fontFamily
        font.pixelSize: Style.font.title
        font.bold: true
        color: Commons.Color.accent
      }
    }

    Column {
      id: overallBlock
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      spacing: 0

      Text {
        textFormat: Text.PlainText
        anchors.right: parent.right
        text: "OVERALL"
        font.family: root.fontFamily
        font.pixelSize: Style.font.caption
        font.bold: true
        color: Qt.darker(root.foreground, 1.5)
      }

      Text {
        textFormat: Text.PlainText
        anchors.right: parent.right
        text: root.formatTime(root.dayTotalSeconds > 0 ? root.dayTotalSeconds : root.totalSeconds)
        font.family: root.fontFamily
        font.pixelSize: Style.font.title
        font.bold: true
        color: root.foreground
      }
    }

    Text {
      textFormat: Text.PlainText
      visible: root.dayTotalSeconds > root.totalSeconds
      anchors.centerIn: parent
      // dayTotalSeconds is 0 for a day with no screen-on time — guard the
      // divide so the label can never render "NaN% focused".
      text: root.dayTotalSeconds > 0 ? Math.round(100 * root.totalSeconds / root.dayTotalSeconds) + "% focused" : ""
      font.family: root.fontFamily
      font.pixelSize: Style.font.caption
      color: Qt.darker(root.foreground, 1.5)
    }

    PanelToolTip {
      visible: statsMouse.containsMouse
      text: "Focused = seconds attributed to the focused app. Overall = all screen-on time (display on, session unlocked)."
      fontFamily: root.fontFamily
    }

    MouseArea {
      id: statsMouse
      anchors.fill: parent
      hoverEnabled: true
      acceptedButtons: Qt.NoButton
    }
  }

  Item {
    width: parent.width
    height: Style.space(20)
    visible: root.unattributedSeconds > 0

    Text {
      textFormat: Text.PlainText
      anchors.left: parent.left
      anchors.verticalCenter: parent.verticalCenter
      width: root.nameColW
      elide: Text.ElideRight
      text: "UNATTRIBUTED"
      font.family: root.fontFamily
      font.pixelSize: Style.font.caption
      color: Qt.darker(root.foreground, 1.5)
    }

    Text {
      textFormat: Text.PlainText
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      width: root.valueColW
      horizontalAlignment: Text.AlignRight
      elide: Text.ElideRight
      text: root.formatTime(root.unattributedSeconds) + " · " + Math.round(100 * root.unattributedSeconds / root.shareBase) + "%"
      font.family: root.fontFamily
      font.pixelSize: Style.font.caption
      color: Qt.darker(root.foreground, 1.2)
    }

    Item {
      anchors.left: parent.left
      anchors.leftMargin: root.nameColW + Style.space(8)
      anchors.right: parent.right
      anchors.rightMargin: root.valueColW + Style.space(8)
      anchors.verticalCenter: parent.verticalCenter
      height: Style.space(12)

      Rectangle {
        anchors.fill: parent
        color: Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.1)
        radius: Style.cornerRadius > 0 ? height / 2 : 0
      }

      Rectangle {
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        width: Math.min(parent.width, Math.max(0, (root.unattributedSeconds / root.shareBase) * parent.width))
        height: parent.height
        color: Qt.darker(root.foreground, 1.5)
        radius: Style.cornerRadius > 0 ? height / 2 : 0
        visible: root.unattributedSeconds > 0
      }
    }

    PanelToolTip {
      visible: unattributedMouse.containsMouse
      text: "Screen-on time with no app attributed — an empty desktop, or a focused window the tracker could not name."
      fontFamily: root.fontFamily
    }

    MouseArea {
      id: unattributedMouse
      anchors.fill: parent
      hoverEnabled: true
      acceptedButtons: Qt.NoButton
    }
  }

  Repeater {
    model: root.visibleApps()

    Item {
      required property var modelData
      width: parent.width
      height: Style.space(20)

      readonly property int seconds: modelData.seconds || 0
      readonly property int pct: Math.round(100 * seconds / root.shareBase)
      readonly property string appIcon: (modelData.icon || "")
      readonly property bool hasIcon: root.showIcons && appIcon !== ""

      Image {
        id: appIconImage
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        width: Style.space(14)
        height: Style.space(14)
        fillMode: Image.PreserveAspectFit
        // Decode at physical pixels — a logical-size decode leaves
        // PNG icons upscaled and blurry on HiDPI displays (kit pattern).
        sourceSize.width: Math.round(width * Screen.devicePixelRatio)
        sourceSize.height: Math.round(height * Screen.devicePixelRatio)
        source: hasIcon ? root.iconSource(appIcon) : ""
        asynchronous: true
        // Hide the slot when the themed name is missing from the user's
        // icon theme — avoids Qt's broken-image placeholder.
        visible: hasIcon && status !== Image.Error
      }

      Text {
        id: nameLabel
        textFormat: Text.PlainText
        anchors.left: parent.left
        anchors.leftMargin: appIconImage.visible ? appIconImage.width + Style.space(6) : 0
        anchors.verticalCenter: parent.verticalCenter
        width: root.nameColW - (appIconImage.visible ? appIconImage.width + Style.space(6) : 0)
        elide: Text.ElideRight
        text: modelData.name || ""
        font.family: root.fontFamily
        font.pixelSize: Style.font.caption
        color: Qt.darker(root.foreground, 1.2)
      }

      Text {
        id: valueLabel
        textFormat: Text.PlainText
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        width: root.valueColW
        horizontalAlignment: Text.AlignRight
        elide: Text.ElideRight
        text: root.formatTime(seconds) + " · " + pct + "%"
        font.family: root.fontFamily
        font.pixelSize: Style.font.caption
        color: root.foreground
      }

      Item {
        anchors.left: parent.left
        anchors.leftMargin: root.nameColW + Style.space(8)
        anchors.right: parent.right
        anchors.rightMargin: root.valueColW + Style.space(8)
        anchors.verticalCenter: parent.verticalCenter
        height: Style.space(12)

        Rectangle {
          anchors.fill: parent
          color: Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.1)
          radius: Style.cornerRadius > 0 ? height / 2 : 0
        }

        Rectangle {
          anchors.left: parent.left
          anchors.verticalCenter: parent.verticalCenter
          width: Math.min(parent.width, Math.max(0, (seconds / root.shareBase) * parent.width))
          height: parent.height
          color: root.foreground
          radius: Style.cornerRadius > 0 ? height / 2 : 0
          visible: seconds > 0
        }
      }

      PanelToolTip {
        visible: rowMouse.containsMouse
        text: (modelData.name || "") + " — " + root.formatTime(seconds) + " (" + pct + "%)"
        fontFamily: root.fontFamily
      }

      MouseArea {
        id: rowMouse
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.NoButton
      }
    }
  }

  Text {
    textFormat: Text.PlainText
    visible: (root.apps || []).length === 0 && root.unattributedSeconds <= 0
    text: "No app data for this period yet."
    font.family: root.fontFamily
    font.pixelSize: Style.font.caption
    color: Qt.darker(root.foreground, 1.5)
  }

  Button {
    visible: (root.apps || []).length > 6
    text: root.showMore ? "SHOW LESS" : "SHOW MORE (" + ((root.apps || []).length - 6) + ")"
    tooltipText: root.showMore ? "Show fewer apps" : "Show all apps"
    bordered: true
    foreground: root.foreground
    fontFamily: root.fontFamily
    fontSize: Style.font.caption
    horizontalPadding: Style.spacing.controlGap
    verticalPadding: Style.spacing.labelGap
    onClicked: root.showMore = !root.showMore
  }
}
