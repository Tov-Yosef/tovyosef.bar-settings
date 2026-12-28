import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons

Flickable {
  id: root
  property var ctx: null

  property bool powered: false
  property var devices: []

  contentHeight: col.implicitHeight
  clip: true
  boundsBehavior: Flickable.StopAtBounds

  function refresh() {
    if (!btProc.running) btProc.running = true
  }

  function togglePower() {
    var next = !root.powered
    root.powered = next
    Quickshell.execDetached(["bluetoothctl", "power", next ? "on" : "off"])
    refreshTimer.restart()
  }

  function toggleDevice(mac, connected) {
    Quickshell.execDetached(["bluetoothctl", connected ? "disconnect" : "connect", mac])
    refreshTimer.restart()
  }

  Component.onCompleted: refresh()

  Timer {
    id: refreshTimer
    interval: 1500
    repeat: false
    onTriggered: root.refresh()
  }

  Process {
    id: btProc
    command: [
      "bash", "-lc",
      "bluetoothctl show 2>/dev/null | grep -q 'Powered: yes' && echo 'power=1' || echo 'power=0'; " +
      "echo '---DEV---'; " +
      "bluetoothctl devices Paired 2>/dev/null | while read -r _ mac name; do " +
      "  [ -z \"$mac\" ] && continue; " +
      "  info=$(bluetoothctl info \"$mac\" 2>/dev/null); " +
      "  conn=$(printf '%s\\n' \"$info\" | grep -q 'Connected: yes' && echo 1 || echo 0); " +
      "  batt=$(printf '%s\\n' \"$info\" | awk -F'[()]' '/Battery Percentage:/{print $2; exit}'); " +
      "  printf '%s\\t%s\\t%s\\t%s\\n' \"$mac\" \"$conn\" \"$batt\" \"$name\"; " +
      "done"
    ]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var text = String(this.text || "")
        var parts = text.split("---DEV---")
        root.powered = (parts[0] || "").indexOf("power=1") >= 0
        var lines = (parts[1] || "").split("\n")
        var list = []
        for (var i = 0; i < lines.length; i++) {
          var row = lines[i].trim()
          if (!row) continue
          var cols = row.split("\t")
          if (cols.length < 4) continue
          list.push({
            mac: cols[0],
            connected: cols[1] === "1",
            battery: cols[2] || "",
            name: cols.slice(3).join(" ").slice(0, 42)
          })
        }
        root.devices = list
      }
    }
  }

  Column {
    id: col
    width: root.width
    spacing: Style.space(12)

    // Adapter toggle card
    Rectangle {
      width: parent.width
      height: Style.space(60)
      radius: Style.cornerRadius
      color: Util.alpha(Commons.Color.menu.text, 0.06)

      Row {
        anchors.left: parent.left
        anchors.leftMargin: Style.space(14)
        anchors.verticalCenter: parent.verticalCenter
        spacing: Style.space(12)

        Text {
          textFormat: Text.PlainText
          text: root.powered ? "󰂯" : "󰂲"
          color: Commons.Color.menu.text
          font.family: Style.font.family
          font.pixelSize: Math.round(Style.font.heading * 1.3)
          anchors.verticalCenter: parent.verticalCenter
        }

        Text {
          textFormat: Text.PlainText
          text: root.ctx ? root.ctx.tStrings.t("bluetooth.adapter") : "Bluetooth"
          color: Commons.Color.menu.text
          font.family: Style.font.menuFamily
          font.pixelSize: Style.font.body
          font.bold: true
          anchors.verticalCenter: parent.verticalCenter
        }
      }

      Rectangle {
        anchors.right: parent.right
        anchors.rightMargin: Style.space(12)
        anchors.verticalCenter: parent.verticalCenter
        height: Style.space(30)
        width: Style.space(58)
        radius: height / 2
        color: root.powered ? Commons.Color.menu.selectedBackground : Util.alpha(Commons.Color.menu.text, 0.14)

        Text {
          textFormat: Text.PlainText
          anchors.centerIn: parent
          text: root.powered ? (root.ctx ? root.ctx.tStrings.t("common.on") : "On") : (root.ctx ? root.ctx.tStrings.t("common.off") : "Off")
          color: root.powered ? Commons.Color.menu.selectedText : Commons.Color.menu.text
          font.family: Style.font.menuFamily
          font.pixelSize: Style.font.caption
          font.bold: true
        }

        MouseArea {
          anchors.fill: parent
          cursorShape: Qt.PointingHandCursor
          onClicked: root.togglePower()
        }
      }
    }

    Item {
      width: parent.width
      height: Style.space(22)

      Text {
        textFormat: Text.PlainText
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        text: root.ctx ? root.ctx.tStrings.t("bluetooth.devices") : "Paired Devices"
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
        color: rfArea.containsMouse ? Util.alpha(Commons.Color.menu.text, 0.14) : "transparent"

        Text {
          textFormat: Text.PlainText
          anchors.centerIn: parent
          text: "󰑐"
          color: Commons.Color.menu.text
          font.family: Style.font.family
          font.pixelSize: Style.font.body
        }

        MouseArea {
          id: rfArea
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: root.refresh()
        }
      }
    }

    Text {
      visible: root.devices.length === 0
      textFormat: Text.PlainText
      text: root.ctx ? root.ctx.tStrings.t("bluetooth.empty") : "No paired devices"
      color: Commons.Color.menu.text
      opacity: 0.55
      font.family: Style.font.menuFamily
      font.pixelSize: Style.font.body
    }

    Column {
      width: parent.width
      spacing: Style.space(6)

      Repeater {
        model: root.devices
        delegate: Rectangle {
          required property var modelData
          width: parent.width
          height: Style.space(52)
          radius: Style.cornerRadius
          color: modelData.connected
            ? Commons.Color.menu.selectedBackground
            : (btArea.containsMouse ? Util.alpha(Commons.Color.menu.text, 0.12) : Util.alpha(Commons.Color.menu.text, 0.05))

          Column {
            anchors.left: parent.left
            anchors.leftMargin: Style.space(12)
            anchors.verticalCenter: parent.verticalCenter
            spacing: 1

            Text {
              textFormat: Text.PlainText
              text: modelData.name || modelData.mac
              color: modelData.connected ? Commons.Color.menu.selectedText : Commons.Color.menu.text
              font.family: Style.font.menuFamily
              font.pixelSize: Style.font.body
              font.bold: modelData.connected
            }

            Text {
              textFormat: Text.PlainText
              text: (modelData.connected ? (root.ctx ? root.ctx.tStrings.t("bluetooth.connected") : "Connected") : modelData.mac) +
                    (modelData.battery ? " · " + modelData.battery + "%" : "")
              color: modelData.connected ? Commons.Color.menu.selectedText : Commons.Color.menu.text
              opacity: 0.72
              font.family: Style.font.menuFamily
              font.pixelSize: Style.font.caption
            }
          }

          Text {
            textFormat: Text.PlainText
            anchors.right: parent.right
            anchors.rightMargin: Style.space(12)
            anchors.verticalCenter: parent.verticalCenter
            text: modelData.connected
              ? (root.ctx ? root.ctx.tStrings.t("bluetooth.disconnect") : "Disconnect")
              : (root.ctx ? root.ctx.tStrings.t("bluetooth.connect") : "Connect")
            color: modelData.connected ? Commons.Color.menu.selectedText : Commons.Color.menu.text
            opacity: 0.85
            font.family: Style.font.menuFamily
            font.pixelSize: Style.font.caption
            font.bold: true
          }

          MouseArea {
            id: btArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.toggleDevice(modelData.mac, modelData.connected)
          }
        }
      }
    }
  }
}
