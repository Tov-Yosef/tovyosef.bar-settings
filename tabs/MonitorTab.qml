import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import "../MonitorLayout.js" as ML

Flickable {
  id: root
  property var ctx: null

  property var monitors: []
  property string selectedName: ""
  property int internalPct: 50
  property int textSizePx: Style.font.baseSize
  property var pendingRects: null
  property string dragName: ""
  property real dragOffsetX: 0
  property real dragOffsetY: 0
  property real dragLogicalX: 0
  property real dragLogicalY: 0

  readonly property var scalePresets: ["1", "1.25", "1.6", "2", "3"]
  readonly property var textSizeStops: [9, 10, 11, 12, 14, 16, 20]
  readonly property var rotationStops: [
    { deg: 0, label: "0°" },
    { deg: 90, label: "90°" },
    { deg: 180, label: "180°" },
    { deg: 270, label: "270°" }
  ]

  readonly property var currentMon: {
    for (var i = 0; i < monitors.length; i++) {
      if (String(monitors[i].name) === selectedName) return monitors[i]
    }
    return monitors.length > 0 ? monitors[0] : null
  }
  readonly property bool isCurrentInternal: !!(currentMon && /^eDP|^LVDS|^DSI/.test(String(currentMon.name || "")))
  readonly property bool isCurrentHeadless: !!(currentMon && /^HEADLESS/i.test(String(currentMon.name || "")))
  readonly property var currentResOptions: currentMon ? ML.resolutionOptions(currentMon.availableModes, currentMon.width, currentMon.height) : []

  readonly property var layoutRects: {
    var list = []
    for (var i = 0; i < monitors.length; i++) list.push(ML.logicalRect(monitors[i]))
    return list
  }
  readonly property var shownRects: pendingRects || layoutRects
  readonly property var bounds: ML.layoutBounds(shownRects)
  readonly property bool canArrange: layoutRects.length > 1

  contentHeight: col.implicitHeight
  clip: true
  boundsBehavior: Flickable.StopAtBounds

  function refresh() {
    if (!monProc.running) monProc.running = true
    if (!briProc.running) briProc.running = true
    root.textSizePx = Style.font.baseSize
  }

  function setInternalBrightness(pct) {
    var clamped = Math.max(5, Math.min(100, Math.round(pct)))
    root.internalPct = clamped
    Quickshell.execDetached(["brightnessctl", "set", clamped + "%"])
  }

  function setMonitorScale(name, scaleVal) {
    if (!name) return
    Quickshell.execDetached(["omarchy-hyprland-monitor-scaling", "--monitor", String(name), String(scaleVal)])
    refreshDelay.restart()
  }

  function setMonitorResolution(name, res) {
    if (!name || !res) return
    Quickshell.execDetached(["omarchy-hyprland-monitor-resolution", "--monitor", String(name), String(res)])
    refreshDelay.restart()
  }

  function setMonitorRotation(name, deg) {
    if (!name) return
    Quickshell.execDetached(["omarchy-hyprland-monitor-rotate", "--monitor", String(name), String(deg)])
    refreshDelay.restart()
  }

  function applyLayout(rects) {
    if (!rects || rects.length < 2) return
    if (ML.sameLayout(rects, ML.normalizeLayout(ML.copyRects(layoutRects)))) return
    root.pendingRects = rects
    var args = ["omarchy-hyprland-monitor-layout"]
    for (var i = 0; i < rects.length; i++) {
      args.push(rects[i].name + "=" + rects[i].x + "x" + rects[i].y)
    }
    Quickshell.execDetached(args)
    refreshDelay.restart()
  }

  function setTextSize(px) {
    root.textSizePx = px
    Quickshell.execDetached(["omarchy-display-text-size", String(px)])
  }

  function resetTextSize() {
    Quickshell.execDetached(["omarchy-display-text-size", "reset"])
    refreshDelay.restart()
  }

  function scaleMatches(current, preset) {
    var a = parseFloat(String(current || ""))
    var b = parseFloat(String(preset || ""))
    return isFinite(a) && isFinite(b) && Math.abs(a - b) < 0.03
  }

  Component.onCompleted: refresh()

  Timer {
    id: refreshDelay
    interval: 750
    repeat: false
    onTriggered: root.refresh()
  }

  Connections {
    target: Style
    function onFontChanged() {
      root.textSizePx = Style.font.baseSize
    }
  }

  Process {
    id: monProc
    command: ["hyprctl", "monitors", "-j"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        try {
          var raw = JSON.parse(String(this.text || "[]"))
          var list = Array.isArray(raw) ? raw : []
          root.monitors = list
          root.pendingRects = null
          if (!root.selectedName && list.length > 0) {
            var focused = list.find ? list.find(function(m) { return m.focused }) : null
            root.selectedName = String((focused || list[0]).name || "")
          }
        } catch (e) {
          root.monitors = []
        }
      }
    }
  }

  Process {
    id: briProc
    command: ["brightnessctl", "-m"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var line = String(this.text || "").split("\n")[0] || ""
        var m = line.match(/(\d+)%/)
        if (m) root.internalPct = parseInt(m[1], 10)
      }
    }
  }

  Column {
    id: col
    width: root.width
    spacing: Style.space(10)

    // Header + refresh
    Item {
      width: parent.width
      height: Style.space(22)

      Text {
        textFormat: Text.PlainText
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        text: root.ctx ? root.ctx.tStrings.t("monitor.connected") : "Connected Displays"
        color: Commons.Color.menu.text
        opacity: 0.6
        font.family: Style.font.menuFamily
        font.pixelSize: Style.font.caption
        font.bold: true
      }

      Rectangle {
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        width: Style.space(26)
        height: width
        radius: Style.cornerRadius
        color: refArea.containsMouse ? Util.alpha(Commons.Color.menu.text, 0.14) : "transparent"

        Text {
          textFormat: Text.PlainText
          anchors.centerIn: parent
          text: "󰑐"
          color: Commons.Color.menu.text
          font.family: Style.font.family
          font.pixelSize: Style.font.body
        }

        MouseArea {
          id: refArea
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: root.refresh()
        }
      }
    }

    // Monitor selector pills (when >1 display)
    Row {
      visible: root.monitors.length > 1
      width: parent.width
      spacing: Style.space(6)

      Repeater {
        model: root.monitors
        delegate: Rectangle {
          required property var modelData
          readonly property string mName: String(modelData.name || "")
          readonly property bool isSel: root.currentMon && String(root.currentMon.name) === mName
          height: Style.space(30)
          width: (parent.width - parent.spacing * (root.monitors.length - 1)) / root.monitors.length
          radius: Style.cornerRadius
          color: isSel
            ? Commons.Color.menu.selectedBackground
            : (selArea.containsMouse ? Util.alpha(Commons.Color.menu.text, 0.14) : Util.alpha(Commons.Color.menu.text, 0.06))

          Text {
            textFormat: Text.PlainText
            anchors.centerIn: parent
            text: "󰍹  " + mName
            color: isSel ? Commons.Color.menu.selectedText : Commons.Color.menu.text
            font.family: Style.font.family
            font.pixelSize: Style.font.caption
            font.bold: isSel
          }

          MouseArea {
            id: selArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.selectedName = mName
          }
        }
      }
    }

    // Selected monitor settings card
    Rectangle {
      visible: !!root.currentMon
      width: parent.width
      height: monCol.implicitHeight + Style.space(22)
      radius: Style.cornerRadius
      color: Util.alpha(Commons.Color.menu.text, 0.06)

      Column {
        id: monCol
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: Style.space(12)
        spacing: Style.space(9)

        // Monitor summary line
        Item {
          width: parent.width
          height: Style.space(22)

          Text {
            textFormat: Text.PlainText
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            text: root.currentMon
              ? (String(root.currentMon.name || "") + "  ·  " + root.currentMon.width + "×" + root.currentMon.height + " @ " + Number(root.currentMon.refreshRate || 0).toFixed(0) + "Hz")
              : ""
            color: Commons.Color.menu.text
            font.family: Style.font.menuFamily
            font.pixelSize: Style.font.body
            font.bold: true
          }

          Text {
            textFormat: Text.PlainText
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            text: root.currentMon ? ("scale " + root.currentMon.scale) : ""
            color: Commons.Color.menu.text
            opacity: 0.65
            font.family: Style.font.menuFamily
            font.pixelSize: Style.font.caption
          }
        }

        // Brightness (internal slider, DDC/CI for external, honest note for HEADLESS)
        Column {
          visible: root.isCurrentInternal
          width: parent.width
          spacing: Style.space(5)

          Item {
            width: parent.width
            height: Style.space(18)

            Text {
              textFormat: Text.PlainText
              anchors.left: parent.left
              text: "󰃟  " + (root.ctx ? root.ctx.tStrings.t("monitor.brightness") : "Brightness")
              color: Commons.Color.menu.text
              opacity: 0.8
              font.family: Style.font.family
              font.pixelSize: Style.font.caption
            }

            Text {
              textFormat: Text.PlainText
              anchors.right: parent.right
              text: root.internalPct + "%"
              color: Commons.Color.menu.text
              font.family: Style.font.menuFamily
              font.pixelSize: Style.font.caption
              font.bold: true
            }
          }

          Item {
            width: parent.width
            height: Style.space(20)

            Rectangle {
              anchors.verticalCenter: parent.verticalCenter
              width: parent.width
              height: Style.space(6)
              radius: height / 2
              color: Util.alpha(Commons.Color.menu.text, 0.14)

              Rectangle {
                height: parent.height
                radius: height / 2
                width: parent.width * (root.internalPct / 100)
                color: Commons.Color.menu.selectedBackground
              }
            }

            Rectangle {
              anchors.verticalCenter: parent.verticalCenter
              x: Math.max(0, Math.min(parent.width - width, parent.width * (root.internalPct / 100) - width / 2))
              width: Style.space(14)
              height: width
              radius: width / 2
              color: Commons.Color.menu.text
            }

            MouseArea {
              anchors.fill: parent
              cursorShape: Qt.PointingHandCursor
              onPressed: function(m) { root.setInternalBrightness((m.x / width) * 100) }
              onPositionChanged: function(m) { if (pressed) root.setInternalBrightness((m.x / width) * 100) }
            }
          }
        }

        // External real display DDC/CI
        Row {
          visible: !root.isCurrentInternal && !root.isCurrentHeadless
          spacing: Style.space(6)

          Text {
            textFormat: Text.PlainText
            text: root.ctx ? root.ctx.tStrings.t("monitor.externalHint") : "External display (DDC/CI)"
            color: Commons.Color.menu.text
            opacity: 0.65
            font.family: Style.font.menuFamily
            font.pixelSize: Style.font.caption
            anchors.verticalCenter: parent.verticalCenter
          }

          Repeater {
            model: ["-10%", "+10%"]
            delegate: Rectangle {
              required property string modelData
              height: Style.space(24)
              width: Style.space(52)
              radius: Style.cornerRadius
              color: ddcArea.containsMouse ? Util.alpha(Commons.Color.menu.text, 0.16) : Util.alpha(Commons.Color.menu.text, 0.08)

              Text {
                textFormat: Text.PlainText
                anchors.centerIn: parent
                text: modelData
                color: Commons.Color.menu.text
                font.family: Style.font.menuFamily
                font.pixelSize: Style.font.caption
              }

              MouseArea {
                id: ddcArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: if (root.currentMon) Quickshell.execDetached(["omarchy", "brightness", "display", "ddc", String(root.currentMon.name), modelData])
              }
            }
          }
        }

        // Headless virtual display brightness explanation
        Text {
          visible: root.isCurrentHeadless
          textFormat: Text.PlainText
          width: parent.width
          text: root.ctx ? root.ctx.tStrings.t("monitor.headlessNote") : "Virtual headless display — no hardware backlight"
          color: Commons.Color.menu.text
          opacity: 0.52
          font.family: Style.font.menuFamily
          font.pixelSize: Math.max(10, Style.font.caption - 1)
          font.italic: true
        }

        // Scale pills
        Column {
          width: parent.width
          spacing: Style.space(4)

          Text {
            textFormat: Text.PlainText
            text: root.ctx ? root.ctx.tStrings.t("monitor.scale") : "Display Scale"
            color: Commons.Color.menu.text
            opacity: 0.7
            font.family: Style.font.menuFamily
            font.pixelSize: Style.font.caption
          }

          Row {
            width: parent.width
            spacing: Style.space(4)

            Repeater {
              model: root.scalePresets
              delegate: Rectangle {
                required property string modelData
                readonly property bool isActive: root.currentMon && root.scaleMatches(root.currentMon.scale, modelData)
                width: (parent.width - parent.spacing * (root.scalePresets.length - 1)) / root.scalePresets.length
                height: Style.space(26)
                radius: Math.max(4, Style.cornerRadius - 2)
                color: isActive
                  ? Commons.Color.menu.selectedBackground
                  : (scArea.containsMouse ? Util.alpha(Commons.Color.menu.text, 0.14) : Util.alpha(Commons.Color.menu.text, 0.08))

                Text {
                  textFormat: Text.PlainText
                  anchors.centerIn: parent
                  text: modelData + "×"
                  color: isActive ? Commons.Color.menu.selectedText : Commons.Color.menu.text
                  font.family: Style.font.menuFamily
                  font.pixelSize: Style.font.caption
                  font.bold: isActive
                }

                MouseArea {
                  id: scArea
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onClicked: if (root.currentMon) root.setMonitorScale(root.currentMon.name, modelData)
                }
              }
            }
          }
        }

        // Resolution pills (when >1 option exists)
        Column {
          visible: root.currentResOptions.length > 1
          width: parent.width
          spacing: Style.space(4)

          Text {
            textFormat: Text.PlainText
            text: root.ctx ? root.ctx.tStrings.t("monitor.resolution") : "Resolution"
            color: Commons.Color.menu.text
            opacity: 0.7
            font.family: Style.font.menuFamily
            font.pixelSize: Style.font.caption
          }

          Row {
            width: parent.width
            spacing: Style.space(4)

            Repeater {
              model: root.currentResOptions
              delegate: Rectangle {
                required property string modelData
                readonly property bool isActive: root.currentMon && (root.currentMon.width + "x" + root.currentMon.height) === modelData
                width: (parent.width - parent.spacing * (root.currentResOptions.length - 1)) / root.currentResOptions.length
                height: Style.space(26)
                radius: Math.max(4, Style.cornerRadius - 2)
                color: isActive
                  ? Commons.Color.menu.selectedBackground
                  : (resArea.containsMouse ? Util.alpha(Commons.Color.menu.text, 0.14) : Util.alpha(Commons.Color.menu.text, 0.08))

                Text {
                  textFormat: Text.PlainText
                  anchors.centerIn: parent
                  text: ML.resolutionLabel(modelData)
                  color: isActive ? Commons.Color.menu.selectedText : Commons.Color.menu.text
                  font.family: Style.font.menuFamily
                  font.pixelSize: Style.font.caption
                  font.bold: isActive
                }

                MouseArea {
                  id: resArea
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onClicked: if (root.currentMon) root.setMonitorResolution(root.currentMon.name, modelData)
                }
              }
            }
          }
        }

        // Rotation pills
        Column {
          width: parent.width
          spacing: Style.space(4)

          Text {
            textFormat: Text.PlainText
            text: root.ctx ? root.ctx.tStrings.t("monitor.rotation") : "Rotation"
            color: Commons.Color.menu.text
            opacity: 0.7
            font.family: Style.font.menuFamily
            font.pixelSize: Style.font.caption
          }

          Row {
            width: parent.width
            spacing: Style.space(4)

            Repeater {
              model: root.rotationStops
              delegate: Rectangle {
                required property var modelData
                readonly property bool isActive: root.currentMon && ((Number(root.currentMon.transform) || 0) % 4) === Math.round(modelData.deg / 90)
                width: (parent.width - parent.spacing * (root.rotationStops.length - 1)) / root.rotationStops.length
                height: Style.space(26)
                radius: Math.max(4, Style.cornerRadius - 2)
                color: isActive
                  ? Commons.Color.menu.selectedBackground
                  : (rotArea.containsMouse ? Util.alpha(Commons.Color.menu.text, 0.14) : Util.alpha(Commons.Color.menu.text, 0.08))

                Text {
                  textFormat: Text.PlainText
                  anchors.centerIn: parent
                  text: modelData.label
                  color: isActive ? Commons.Color.menu.selectedText : Commons.Color.menu.text
                  font.family: Style.font.menuFamily
                  font.pixelSize: Style.font.caption
                  font.bold: isActive
                }

                MouseArea {
                  id: rotArea
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onClicked: if (root.currentMon) root.setMonitorRotation(root.currentMon.name, modelData.deg)
                }
              }
            }
          }
        }
      }
    }

    // INTERACTIVE DRAG-AND-DROP MONITOR ARRANGEMENT MAP (shown when 2+ monitors connected)
    Rectangle {
      visible: root.canArrange
      width: parent.width
      height: Style.space(160)
      radius: Style.cornerRadius
      color: Util.alpha(Commons.Color.menu.text, 0.06)

      Column {
        anchors.fill: parent
        anchors.margins: Style.space(10)
        spacing: Style.space(6)

        Item {
          width: parent.width
          height: Style.space(18)

          Text {
            textFormat: Text.PlainText
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            text: root.ctx ? root.ctx.tStrings.t("monitor.arrangement") : "Arrangement (drag to reposition)"
            color: Commons.Color.menu.text
            opacity: 0.72
            font.family: Style.font.menuFamily
            font.pixelSize: Style.font.caption
            font.bold: true
          }

          Row {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: Style.space(4)

            Repeater {
              model: [
                { label: root.ctx ? root.ctx.tStrings.t("monitor.mirror") : "Mirror", mode: "on" },
                { label: root.ctx ? root.ctx.tStrings.t("monitor.extend") : "Extend", mode: "off" }
              ]
              delegate: Rectangle {
                required property var modelData
                height: Style.space(20)
                width: mrTxt.implicitWidth + Style.space(12)
                radius: Style.cornerRadius
                color: mrArea.containsMouse ? Util.alpha(Commons.Color.menu.text, 0.16) : Util.alpha(Commons.Color.menu.text, 0.08)

                Text {
                  id: mrTxt
                  textFormat: Text.PlainText
                  anchors.centerIn: parent
                  text: modelData.label
                  color: Commons.Color.menu.text
                  font.family: Style.font.menuFamily
                  font.pixelSize: Math.max(10, Style.font.caption - 1)
                }

                MouseArea {
                  id: mrArea
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onClicked: {
                    Quickshell.execDetached(["omarchy-hyprland-monitor-internal-mirror", modelData.mode])
                    refreshDelay.restart()
                  }
                }
              }
            }
          }
        }

        // Scaled layout canvas
        Item {
          id: mapCanvas
          width: parent.width
          height: parent.height - Style.space(24)
          clip: true

          readonly property real pad: Style.space(12)
          readonly property real scaleFactor: Math.min(
            (width - pad * 2) / Math.max(1, root.bounds.w),
            (height - pad * 2) / Math.max(1, root.bounds.h)
          ) * 0.85
          readonly property real originX: (width - root.bounds.w * scaleFactor) / 2 - root.bounds.x * scaleFactor
          readonly property real originY: (height - root.bounds.h * scaleFactor) / 2 - root.bounds.y * scaleFactor

          Rectangle {
            anchors.fill: parent
            radius: Math.max(4, Style.cornerRadius - 2)
            color: Util.alpha(Commons.Color.menu.text, 0.04)
          }

          Repeater {
            model: root.shownRects
            delegate: Rectangle {
              id: dispBox
              required property var modelData
              readonly property bool isDragging: root.dragName === modelData.name
              readonly property bool isSelected: root.currentMon && String(root.currentMon.name) === modelData.name

              x: mapCanvas.originX + (isDragging ? root.dragLogicalX : modelData.x) * mapCanvas.scaleFactor
              y: mapCanvas.originY + (isDragging ? root.dragLogicalY : modelData.y) * mapCanvas.scaleFactor
              width: Math.max(Style.space(34), modelData.w * mapCanvas.scaleFactor)
              height: Math.max(Style.space(24), modelData.h * mapCanvas.scaleFactor)
              z: isDragging ? 10 : (isSelected ? 2 : 1)
              radius: Math.max(4, Style.cornerRadius - 2)
              color: isSelected
                ? Commons.Color.menu.selectedBackground
                : Util.alpha(Commons.Color.menu.text, isDragging ? 0.25 : 0.14)
              border.width: isDragging || isSelected ? 2 : 1
              border.color: isDragging
                ? Commons.Color.menu.text
                : (isSelected ? Commons.Color.menu.selectedText : Util.alpha(Commons.Color.menu.text, 0.35))

              Column {
                anchors.centerIn: parent
                spacing: 0

                Text {
                  textFormat: Text.PlainText
                  anchors.horizontalCenter: parent.horizontalCenter
                  text: dispBox.modelData.name
                  color: dispBox.isSelected ? Commons.Color.menu.selectedText : Commons.Color.menu.text
                  font.family: Style.font.menuFamily
                  font.pixelSize: Math.max(9, Style.font.caption - 1)
                  font.bold: true
                }

                Text {
                  textFormat: Text.PlainText
                  anchors.horizontalCenter: parent.horizontalCenter
                  text: dispBox.modelData.w + "×" + dispBox.modelData.h
                  color: dispBox.isSelected ? Commons.Color.menu.selectedText : Commons.Color.menu.text
                  opacity: 0.72
                  font.family: Style.font.menuFamily
                  font.pixelSize: Math.max(8, Style.font.caption - 3)
                }
              }

              MouseArea {
                anchors.fill: parent
                cursorShape: dispBox.isDragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                preventStealing: true
                onPressed: function(m) {
                  root.selectedName = dispBox.modelData.name
                  root.dragName = dispBox.modelData.name
                  var p = mapToItem(mapCanvas, m.x, m.y)
                  root.dragLogicalX = dispBox.modelData.x
                  root.dragLogicalY = dispBox.modelData.y
                  root.dragOffsetX = p.x - dispBox.x
                  root.dragOffsetY = p.y - dispBox.y
                }
                onPositionChanged: function(m) {
                  if (!pressed || root.dragName !== dispBox.modelData.name) return
                  var p = mapToItem(mapCanvas, m.x, m.y)
                  root.dragLogicalX = (p.x - root.dragOffsetX - mapCanvas.originX) / mapCanvas.scaleFactor
                  root.dragLogicalY = (p.y - root.dragOffsetY - mapCanvas.originY) / mapCanvas.scaleFactor
                }
                onReleased: {
                  if (root.dragName !== dispBox.modelData.name) return
                  var targetX = root.dragLogicalX
                  var targetY = root.dragLogicalY
                  var name = root.dragName
                  root.dragName = ""
                  var nextLayout = ML.dropDisplay(root.shownRects, name, targetX, targetY, 180)
                  if (nextLayout) root.applyLayout(nextLayout)
                }
                onCanceled: {
                  root.dragName = ""
                }
              }
            }
          }
        }
      }
    }

    // Text Size card
    Rectangle {
      width: parent.width
      height: tsCol.implicitHeight + Style.space(20)
      radius: Style.cornerRadius
      color: Util.alpha(Commons.Color.menu.text, 0.06)

      Column {
        id: tsCol
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: Style.space(12)
        spacing: Style.space(6)

        Item {
          width: parent.width
          height: Style.space(22)

          Text {
            textFormat: Text.PlainText
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            text: (root.ctx ? root.ctx.tStrings.t("monitor.textSize") : "Text Size") + "  ·  " + root.textSizePx + " px"
            color: Commons.Color.menu.text
            font.family: Style.font.menuFamily
            font.pixelSize: Style.font.body
            font.bold: true
          }

          Rectangle {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            height: Style.space(22)
            width: rstTxt.implicitWidth + Style.space(14)
            radius: Style.cornerRadius
            color: rstArea.containsMouse ? Util.alpha(Commons.Color.menu.text, 0.16) : Util.alpha(Commons.Color.menu.text, 0.08)

            Text {
              id: rstTxt
              textFormat: Text.PlainText
              anchors.centerIn: parent
              text: root.ctx ? root.ctx.tStrings.t("monitor.reset") : "Reset"
              color: Commons.Color.menu.text
              opacity: 0.85
              font.family: Style.font.menuFamily
              font.pixelSize: Math.max(10, Style.font.caption - 1)
            }

            MouseArea {
              id: rstArea
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: root.resetTextSize()
            }
          }
        }

        Row {
          width: parent.width
          spacing: Style.space(4)

          Repeater {
            model: root.textSizeStops
            delegate: Rectangle {
              required property int modelData
              readonly property bool isActive: root.textSizePx === modelData
              width: (parent.width - parent.spacing * (root.textSizeStops.length - 1)) / root.textSizeStops.length
              height: Style.space(26)
              radius: Math.max(4, Style.cornerRadius - 2)
              color: isActive
                ? Commons.Color.menu.selectedBackground
                : (tsArea.containsMouse ? Util.alpha(Commons.Color.menu.text, 0.14) : Util.alpha(Commons.Color.menu.text, 0.08))

              Text {
                textFormat: Text.PlainText
                anchors.centerIn: parent
                text: String(modelData)
                color: isActive ? Commons.Color.menu.selectedText : Commons.Color.menu.text
                font.family: Style.font.menuFamily
                font.pixelSize: Style.font.caption
                font.bold: isActive
              }

              MouseArea {
                id: tsArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.setTextSize(modelData)
              }
            }
          }
        }
      }
    }

    // Night Light quick toggle row
    Rectangle {
      width: parent.width
      height: Style.space(38)
      radius: Style.cornerRadius
      color: root.ctx && root.ctx.nightOn
        ? Commons.Color.menu.selectedBackground
        : (nlArea.containsMouse ? Util.alpha(Commons.Color.menu.text, 0.12) : Util.alpha(Commons.Color.menu.text, 0.06))

      Row {
        anchors.centerIn: parent
        spacing: Style.space(8)

        Text {
          textFormat: Text.PlainText
          text: "󰖔"
          color: root.ctx && root.ctx.nightOn ? Commons.Color.menu.selectedText : Commons.Color.menu.text
          font.family: Style.font.family
          font.pixelSize: Style.font.body
        }

        Text {
          textFormat: Text.PlainText
          text: root.ctx ? root.ctx.tStrings.t("toggle.nightlight") : "Night Light"
          color: root.ctx && root.ctx.nightOn ? Commons.Color.menu.selectedText : Commons.Color.menu.text
          font.family: Style.font.menuFamily
          font.pixelSize: Style.font.body
        }
      }

      MouseArea {
        id: nlArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: {
          if (!root.ctx) return
          root.ctx.nightOn = !root.ctx.nightOn
          root.ctx.runArgv(["omarchy", "toggle", "nightlight"])
        }
      }
    }
  }
}
