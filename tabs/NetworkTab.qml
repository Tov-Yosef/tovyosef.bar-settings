import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons

Flickable {
  id: root
  property var ctx: null

  property bool wifiEnabled: true
  property string activeSsid: ""
  property string localIp: ""
  property string tailscaleIp: ""
  property var networks: []
  property bool scanning: false

  contentHeight: col.implicitHeight
  clip: true
  boundsBehavior: Flickable.StopAtBounds

  function refresh() {
    if (netProc.running) return
    root.scanning = true
    netProc.running = true
  }

  function toggleWifi() {
    var next = !root.wifiEnabled
    root.wifiEnabled = next
    Quickshell.execDetached(["nmcli", "radio", "wifi", next ? "on" : "off"])
    if (next) refreshTimer.restart()
    else root.networks = []
  }

  Component.onCompleted: refresh()

  Timer {
    id: refreshTimer
    interval: 1500
    repeat: false
    onTriggered: root.refresh()
  }

  Process {
    id: netProc
    command: [
      "bash", "-lc",
      "printf 'radio=%s\\n' \"$(nmcli radio wifi 2>/dev/null)\"; " +
      "printf 'ip=%s\\n' \"$(ip -4 route get 1.1.1.1 2>/dev/null | awk '{for(i=1;i<=NF;i++) if($i==\"src\") {print $(i+1); exit}}')\"; " +
      "printf 'ts=%s\\n' \"$(tailscale ip -4 2>/dev/null | head -n1)\"; " +
      "echo '---WIFI---'; " +
      "nmcli -t -f IN-USE,SIGNAL,SECURITY,SSID dev wifi list --rescan no 2>/dev/null | head -n 18"
    ]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        root.scanning = false
        var text = String(this.text || "")
        var parts = text.split("---WIFI---")
        var hdr = (parts[0] || "").split("\n")
        for (var i = 0; i < hdr.length; i++) {
          var l = hdr[i].trim()
          if (l.indexOf("radio=") === 0) root.wifiEnabled = l.slice(6).trim() === "enabled"
          else if (l.indexOf("ip=") === 0) root.localIp = l.slice(3).trim()
          else if (l.indexOf("ts=") === 0) root.tailscaleIp = l.slice(3).trim()
        }
        var lines = (parts[1] || "").split("\n")
        var seen = {}
        var list = []
        root.activeSsid = ""
        for (var j = 0; j < lines.length; j++) {
          var row = lines[j].trim()
          if (!row) continue
          var cols = row.split(":")
          if (cols.length < 4) continue
          var inUse = cols[0] === "*"
          var signal = parseInt(cols[1], 10) || 0
          var sec = cols[2] || ""
          var ssid = cols.slice(3).join(":").trim()
          if (!ssid || seen[ssid]) continue
          seen[ssid] = true
          if (inUse) root.activeSsid = ssid
          list.push({ inUse: inUse, signal: signal, sec: sec, ssid: ssid })
        }
        root.networks = list
      }
    }
  }

  Column {
    id: col
    width: root.width
    spacing: Style.space(12)

    // Wi-Fi toggle & active card
    Rectangle {
      width: parent.width
      height: Style.space(64)
      radius: Style.cornerRadius
      color: Util.alpha(Commons.Color.menu.text, 0.06)

      Row {
        anchors.left: parent.left
        anchors.leftMargin: Style.space(14)
        anchors.verticalCenter: parent.verticalCenter
        spacing: Style.space(12)

        Text {
          textFormat: Text.PlainText
          text: root.wifiEnabled ? "󰖩" : "󰖪"
          color: Commons.Color.menu.text
          font.family: Style.font.family
          font.pixelSize: Math.round(Style.font.heading * 1.3)
          anchors.verticalCenter: parent.verticalCenter
        }

        Column {
          anchors.verticalCenter: parent.verticalCenter
          spacing: 1

          Text {
            textFormat: Text.PlainText
            text: root.activeSsid || (root.wifiEnabled ? (root.ctx ? root.ctx.tStrings.t("network.wifi") : "Wi-Fi") : (root.ctx ? root.ctx.tStrings.t("common.off") : "Off"))
            color: Commons.Color.menu.text
            font.family: Style.font.menuFamily
            font.pixelSize: Style.font.body
            font.bold: true
          }

          Text {
            textFormat: Text.PlainText
            text: root.localIp ? root.localIp : (root.ctx ? root.ctx.tStrings.t("network.disconnected") : "Disconnected")
            color: Commons.Color.menu.text
            opacity: 0.65
            font.family: Style.font.menuFamily
            font.pixelSize: Style.font.caption
          }
        }
      }

      Rectangle {
        anchors.right: parent.right
        anchors.rightMargin: Style.space(12)
        anchors.verticalCenter: parent.verticalCenter
        height: Style.space(30)
        width: Style.space(58)
        radius: height / 2
        color: root.wifiEnabled ? Commons.Color.menu.selectedBackground : Util.alpha(Commons.Color.menu.text, 0.14)

        Text {
          textFormat: Text.PlainText
          anchors.centerIn: parent
          text: root.wifiEnabled ? (root.ctx ? root.ctx.tStrings.t("common.on") : "On") : (root.ctx ? root.ctx.tStrings.t("common.off") : "Off")
          color: root.wifiEnabled ? Commons.Color.menu.selectedText : Commons.Color.menu.text
          font.family: Style.font.menuFamily
          font.pixelSize: Style.font.caption
          font.bold: true
        }

        MouseArea {
          anchors.fill: parent
          cursorShape: Qt.PointingHandCursor
          onClicked: root.toggleWifi()
        }
      }
    }

    // Tailscale status pill
    Rectangle {
      visible: root.tailscaleIp.length > 0
      width: parent.width
      height: Style.space(40)
      radius: Style.cornerRadius
      color: Util.alpha(Commons.Color.menu.text, 0.05)

      Row {
        anchors.left: parent.left
        anchors.leftMargin: Style.space(14)
        anchors.verticalCenter: parent.verticalCenter
        spacing: Style.space(8)

        Text {
          textFormat: Text.PlainText
          text: root.ctx ? root.ctx.tStrings.t("network.tailscale") : "Tailscale"
          color: Commons.Color.menu.text
          font.family: Style.font.menuFamily
          font.pixelSize: Style.font.body
          font.bold: true
        }

        Text {
          textFormat: Text.PlainText
          text: root.tailscaleIp
          color: Commons.Color.menu.text
          opacity: 0.68
          font.family: Style.font.menuFamily
          font.pixelSize: Style.font.caption
        }
      }
    }

    // Networks list header
    Item {
      width: parent.width
      height: Style.space(22)

      Text {
        textFormat: Text.PlainText
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        text: root.ctx ? root.ctx.tStrings.t("network.networks") : "Available Networks"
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
      visible: root.networks.length === 0
      textFormat: Text.PlainText
      text: root.scanning
        ? (root.ctx ? root.ctx.tStrings.t("network.scanning") : "Scanning…")
        : (root.ctx ? root.ctx.tStrings.t("network.empty") : "No Wi-Fi networks found")
      color: Commons.Color.menu.text
      opacity: 0.55
      font.family: Style.font.menuFamily
      font.pixelSize: Style.font.body
    }

    Column {
      width: parent.width
      spacing: Style.space(4)

      Repeater {
        model: root.networks
        delegate: Rectangle {
          required property var modelData
          width: parent.width
          height: Style.space(40)
          radius: Style.cornerRadius
          color: modelData.inUse
            ? Commons.Color.menu.selectedBackground
            : (wArea.containsMouse ? Util.alpha(Commons.Color.menu.text, 0.12) : Util.alpha(Commons.Color.menu.text, 0.05))

          Row {
            anchors.left: parent.left
            anchors.leftMargin: Style.space(12)
            anchors.verticalCenter: parent.verticalCenter
            spacing: Style.space(10)

            Text {
              textFormat: Text.PlainText
              text: "󰖩"
              color: modelData.inUse ? Commons.Color.menu.selectedText : Commons.Color.menu.text
              font.family: Style.font.family
              font.pixelSize: Style.font.body
              anchors.verticalCenter: parent.verticalCenter
            }

            Text {
              textFormat: Text.PlainText
              text: modelData.ssid
              color: modelData.inUse ? Commons.Color.menu.selectedText : Commons.Color.menu.text
              font.family: Style.font.menuFamily
              font.pixelSize: Style.font.body
              font.bold: modelData.inUse
              anchors.verticalCenter: parent.verticalCenter
            }
          }

          Text {
            textFormat: Text.PlainText
            anchors.right: parent.right
            anchors.rightMargin: Style.space(12)
            anchors.verticalCenter: parent.verticalCenter
            text: (modelData.inUse ? "󰄬  " : "") + modelData.signal + "%"
            color: modelData.inUse ? Commons.Color.menu.selectedText : Commons.Color.menu.text
            opacity: 0.78
            font.family: Style.font.family
            font.pixelSize: Style.font.caption
          }

          MouseArea {
            id: wArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
              if (!modelData.inUse) {
                Quickshell.execDetached(["nmcli", "dev", "wifi", "connect", modelData.ssid])
                refreshTimer.restart()
              }
            }
          }
        }
      }
    }
  }
}
