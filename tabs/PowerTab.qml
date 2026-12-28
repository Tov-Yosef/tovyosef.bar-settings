import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons

Flickable {
  id: root
  property var ctx: null

  property bool hasBattery: false
  property int capacity: 0
  property string batStatus: "Unknown"
  property real powerWatts: 0
  property real voltageV: 0
  property real energyNowWh: 0
  property real energyFullWh: 0
  property real energyDesignWh: 0
  property int healthPct: 0
  property string tech: ""
  property string modelName: ""
  property string manufacturer: ""
  property string activeProfile: "balanced"

  contentHeight: col.implicitHeight
  clip: true
  boundsBehavior: Flickable.StopAtBounds

  function refresh() {
    if (!batProc.running) batProc.running = true
  }

  function setProfile(profile) {
    root.activeProfile = profile
    Quickshell.execDetached(["powerprofilesctl", "set", profile])
  }

  Component.onCompleted: refresh()

  Timer {
    interval: 5000
    repeat: true
    running: !!(root.ctx && root.ctx.opened && root.ctx.activeTab === "power")
    onTriggered: root.refresh()
  }

  Process {
    id: batProc
    command: [
      "bash", "-lc",
      "BAT=$(ls -d /sys/class/power_supply/BAT* 2>/dev/null | head -n1); " +
      "if [ -n \"$BAT\" ]; then " +
      "  echo 'has=1'; " +
      "  for f in status capacity power_now voltage_now energy_now energy_full energy_full_design technology model_name manufacturer; do " +
      "    [ -r \"$BAT/$f\" ] && printf '%s=%s\\n' \"$f\" \"$(cat \"$BAT/$f\")\"; " +
      "  done; " +
      "else echo 'has=0'; fi; " +
      "printf 'profile=%s\\n' \"$(powerprofilesctl get 2>/dev/null)\""
    ]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var lines = String(this.text || "").split("\n")
        for (var i = 0; i < lines.length; i++) {
          var line = lines[i].trim()
          var eq = line.indexOf("=")
          if (eq <= 0) continue
          var k = line.slice(0, eq)
          var v = line.slice(eq + 1).trim()
          if (k === "has") root.hasBattery = (v === "1")
          else if (k === "capacity") root.capacity = parseInt(v, 10) || 0
          else if (k === "status") root.batStatus = v
          else if (k === "power_now") root.powerWatts = (parseFloat(v) || 0) / 1e6
          else if (k === "voltage_now") root.voltageV = (parseFloat(v) || 0) / 1e6
          else if (k === "energy_now") root.energyNowWh = (parseFloat(v) || 0) / 1e6
          else if (k === "energy_full") root.energyFullWh = (parseFloat(v) || 0) / 1e6
          else if (k === "energy_full_design") root.energyDesignWh = (parseFloat(v) || 0) / 1e6
          else if (k === "technology") root.tech = v
          else if (k === "model_name") root.modelName = v
          else if (k === "manufacturer") root.manufacturer = v
          else if (k === "profile" && v) root.activeProfile = v
        }
        if (root.energyDesignWh > 0) {
          root.healthPct = Math.min(100, Math.round((root.energyFullWh / root.energyDesignWh) * 100))
        }
      }
    }
  }

  Column {
    id: col
    width: root.width
    spacing: Style.space(12)

    // Battery hero card
    Rectangle {
      width: parent.width
      height: root.hasBattery ? Style.space(98) : Style.space(56)
      radius: Style.cornerRadius
      color: Util.alpha(Commons.Color.menu.text, 0.06)

      Column {
        visible: root.hasBattery
        anchors.fill: parent
        anchors.margins: Style.space(14)
        spacing: Style.space(8)

        Item {
          width: parent.width
          height: Style.space(32)

          Row {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            spacing: Style.space(10)

            Text {
              textFormat: Text.PlainText
              text: root.batStatus === "Charging" ? "󰂄" : "󰉁"
              color: Commons.Color.menu.text
              font.family: Style.font.family
              font.pixelSize: Math.round(Style.font.heading * 1.45)
              anchors.verticalCenter: parent.verticalCenter
            }

            Column {
              anchors.verticalCenter: parent.verticalCenter
              spacing: 0

              Text {
                textFormat: Text.PlainText
                text: root.capacity + "%"
                color: Commons.Color.menu.text
                font.family: Style.font.menuFamily
                font.pixelSize: Math.round(Style.font.heading * 1.25)
                font.bold: true
              }

              Text {
                textFormat: Text.PlainText
                text: root.batStatus
                color: Commons.Color.menu.text
                opacity: 0.68
                font.family: Style.font.menuFamily
                font.pixelSize: Style.font.caption
              }
            }
          }

          Text {
            textFormat: Text.PlainText
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            text: root.powerWatts.toFixed(1) + " W"
            color: Commons.Color.menu.text
            font.family: Style.font.menuFamily
            font.pixelSize: Style.font.subtitle
            font.bold: true
          }
        }

        Rectangle {
          width: parent.width
          height: Style.space(8)
          radius: height / 2
          color: Util.alpha(Commons.Color.menu.text, 0.14)

          Rectangle {
            height: parent.height
            radius: height / 2
            width: parent.width * Math.max(0, Math.min(1, root.capacity / 100))
            color: root.capacity <= 15 && root.batStatus !== "Charging" ? "#ff6b6b" : Commons.Color.menu.selectedBackground
          }
        }
      }

      Text {
        visible: !root.hasBattery
        anchors.centerIn: parent
        textFormat: Text.PlainText
        text: root.ctx ? root.ctx.tStrings.t("power.noBattery") : "AC power"
        color: Commons.Color.menu.text
        opacity: 0.72
        font.family: Style.font.menuFamily
        font.pixelSize: Style.font.body
      }
    }

    // Battery metrics grid
    Grid {
      visible: root.hasBattery
      width: parent.width
      columns: 2
      spacing: Style.space(8)

      Repeater {
        model: [
          { icon: "󰗶", label: root.ctx ? root.ctx.tStrings.t("power.health") : "Health", val: root.healthPct + "%" },
          { icon: "󰉁", label: root.ctx ? root.ctx.tStrings.t("power.voltage") : "Voltage", val: root.voltageV.toFixed(2) + " V" },
          { icon: "󰂄", label: root.ctx ? root.ctx.tStrings.t("power.energy") : "Energy", val: root.energyNowWh.toFixed(1) + " / " + root.energyFullWh.toFixed(1) + " Wh" },
          { icon: "󰄪", label: "Design", val: root.energyDesignWh.toFixed(1) + " Wh" }
        ]
        delegate: Rectangle {
          required property var modelData
          width: (parent.width - parent.spacing) / 2
          height: Style.space(52)
          radius: Style.cornerRadius
          color: Util.alpha(Commons.Color.menu.text, 0.05)

          Column {
            anchors.left: parent.left
            anchors.leftMargin: Style.space(12)
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2

            Text {
              textFormat: Text.PlainText
              text: modelData.icon + "  " + modelData.label
              color: Commons.Color.menu.text
              opacity: 0.62
              font.family: Style.font.family
              font.pixelSize: Style.font.caption
            }

            Text {
              textFormat: Text.PlainText
              text: modelData.val
              color: Commons.Color.menu.text
              font.family: Style.font.menuFamily
              font.pixelSize: Style.font.body
              font.bold: true
            }
          }
        }
      }
    }

    Text {
      visible: root.hasBattery && (root.manufacturer || root.modelName || root.tech)
      textFormat: Text.PlainText
      text: [root.manufacturer, root.modelName, root.tech].filter(function(x) { return x }).join(" · ")
      color: Commons.Color.menu.text
      opacity: 0.52
      font.family: Style.font.menuFamily
      font.pixelSize: Style.font.caption
    }

    // Power Profile selector
    Text {
      textFormat: Text.PlainText
      text: root.ctx ? root.ctx.tStrings.t("power.profile") : "Power Profile"
      color: Commons.Color.menu.text
      opacity: 0.6
      font.family: Style.font.menuFamily
      font.pixelSize: Style.font.caption
      font.bold: true
    }

    Row {
      width: parent.width
      spacing: Style.space(6)

      Repeater {
        model: [
          { id: "power-saver", labelKey: "power.profile.power-saver" },
          { id: "balanced", labelKey: "power.profile.balanced" },
          { id: "performance", labelKey: "power.profile.performance" }
        ]
        delegate: Rectangle {
          required property var modelData
          readonly property bool isActive: root.activeProfile === modelData.id
          width: (parent.width - parent.spacing * 2) / 3
          height: Style.space(36)
          radius: Style.cornerRadius
          color: isActive
            ? Commons.Color.menu.selectedBackground
            : (profArea.containsMouse ? Util.alpha(Commons.Color.menu.text, 0.14) : Util.alpha(Commons.Color.menu.text, 0.06))

          Text {
            textFormat: Text.PlainText
            anchors.centerIn: parent
            text: root.ctx ? root.ctx.tStrings.t(modelData.labelKey) : modelData.id
            color: isActive ? Commons.Color.menu.selectedText : Commons.Color.menu.text
            font.family: Style.font.menuFamily
            font.pixelSize: Style.font.body
            font.bold: isActive
          }

          MouseArea {
            id: profArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.setProfile(modelData.id)
          }
        }
      }
    }

    // Session actions
    Text {
      textFormat: Text.PlainText
      text: root.ctx ? root.ctx.tStrings.t("power.session") : "Session"
      color: Commons.Color.menu.text
      opacity: 0.6
      font.family: Style.font.menuFamily
      font.pixelSize: Style.font.caption
      font.bold: true
    }

    Grid {
      width: parent.width
      columns: 2
      spacing: Style.space(6)

      Repeater {
        model: [
          { icon: "󰌾", labelKey: "power.lock", argv: ["omarchy-system-lock"] },
          { icon: "󰒲", labelKey: "power.suspend", argv: ["systemctl", "suspend"] },
          { icon: "󰜉", labelKey: "power.reboot", argv: ["omarchy", "system", "reboot"] },
          { icon: "󰐥", labelKey: "power.shutdown", argv: ["omarchy", "system", "shutdown"] }
        ]
        delegate: Rectangle {
          required property var modelData
          width: (parent.width - parent.spacing) / 2
          height: Style.space(38)
          radius: Style.cornerRadius
          color: actArea.containsMouse ? Commons.Color.menu.selectedBackground : Util.alpha(Commons.Color.menu.text, 0.06)

          Row {
            anchors.centerIn: parent
            spacing: Style.space(8)

            Text {
              textFormat: Text.PlainText
              text: modelData.icon
              color: actArea.containsMouse ? Commons.Color.menu.selectedText : Commons.Color.menu.text
              font.family: Style.font.family
              font.pixelSize: Style.font.body
            }

            Text {
              textFormat: Text.PlainText
              text: root.ctx ? root.ctx.tStrings.t(modelData.labelKey) : modelData.labelKey
              color: actArea.containsMouse ? Commons.Color.menu.selectedText : Commons.Color.menu.text
              font.family: Style.font.menuFamily
              font.pixelSize: Style.font.body
            }
          }

          MouseArea {
            id: actArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
              if (root.ctx) root.ctx.close()
              Quickshell.execDetached(modelData.argv)
            }
          }
        }
      }
    }
  }
}
