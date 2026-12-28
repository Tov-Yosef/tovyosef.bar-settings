import QtQuick
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import "../ControlModel.js" as ControlModel

Flickable {
  id: root
  property var ctx: null

  contentHeight: col.implicitHeight
  clip: true
  boundsBehavior: Flickable.StopAtBounds

  property real prevTotal: 0
  property real prevIdle: 0
  property real prevRx: 0
  property real prevTx: 0
  property real prevTs: 0

  property int cpuPct: 0
  property var cpuHistory: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
  property int memPct: 0
  property string memDetail: ""
  property int diskPct: 0
  property string diskDetail: ""
  property string tempText: "—"
  property string loadText: "—"
  property string netRxText: "0 B/s"
  property string netTxText: "0 B/s"
  property var procs: []

  function poll() {
    if (!statProc.running) statProc.running = true
  }

  Component.onCompleted: poll()

  // Runs ONLY while Control Center is open & on this tab (zero idle CPU!)
  Timer {
    interval: 1500
    repeat: true
    running: !!(root.ctx && root.ctx.opened && root.ctx.activeTab === "sysmon")
    onTriggered: root.poll()
  }

  Process {
    id: statProc
    command: [
      "bash", "-lc",
      "head -n 1 /proc/stat; " +
      "echo '---MEM---'; grep -E '^(MemTotal|MemAvailable):' /proc/meminfo; " +
      "echo '---LOAD---'; cat /proc/loadavg; " +
      "echo '---DISK---'; df -B1 / | tail -n 1; " +
      "echo '---TEMP---'; sensors 2>/dev/null | grep -m1 -oE '[0-9]+\\.[0-9]+°C' || echo '—'; " +
      "echo '---NET---'; awk 'NR>2 && $1!~/lo:/{rx+=$2; tx+=$10} END{print rx, tx}' /proc/net/dev; " +
      "echo '---PS---'; ps -eo pid,pcpu,pmem,comm --sort=-pcpu | sed -n '2,7p'"
    ]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var text = String(this.text || "")
        var sections = text.split(/---[A-Z]+---/)
        if (sections.length < 7) return

        // CPU
        var cpuLine = (sections[0] || "").trim().split(/\s+/)
        if (cpuLine.length >= 5) {
          var total = 0
          for (var i = 1; i < cpuLine.length; i++) total += parseFloat(cpuLine[i]) || 0
          var idle = (parseFloat(cpuLine[4]) || 0) + (parseFloat(cpuLine[5]) || 0)
          if (root.prevTotal > 0 && total > root.prevTotal) {
            var pct = Math.round(((total - root.prevTotal - (idle - root.prevIdle)) / (total - root.prevTotal)) * 100)
            root.cpuPct = Math.max(0, Math.min(100, pct))
            var h = root.cpuHistory.slice(1)
            h.push(root.cpuPct)
            root.cpuHistory = h
          }
          root.prevTotal = total
          root.prevIdle = idle
        }

        // MEM
        var memTotal = 0, memAvail = 0
        var mLines = (sections[1] || "").trim().split("\n")
        for (var m = 0; m < mLines.length; m++) {
          var mp = mLines[m].split(/\s+/)
          if (mp[0] === "MemTotal:") memTotal = (parseFloat(mp[1]) || 0) * 1024
          else if (mp[0] === "MemAvailable:") memAvail = (parseFloat(mp[1]) || 0) * 1024
        }
        if (memTotal > 0) {
          var used = Math.max(0, memTotal - memAvail)
          root.memPct = Math.round((used / memTotal) * 100)
          root.memDetail = ControlModel.formatBytes(used) + " / " + ControlModel.formatBytes(memTotal)
        }

        // LOAD
        var ld = (sections[2] || "").trim().split(/\s+/)
        if (ld.length >= 3) root.loadText = ld[0] + " · " + ld[1] + " · " + ld[2]

        // DISK
        var dk = (sections[3] || "").trim().split(/\s+/)
        if (dk.length >= 5) {
          root.diskDetail = ControlModel.formatBytes(parseFloat(dk[2]) || 0) + " / " + ControlModel.formatBytes(parseFloat(dk[1]) || 0)
          root.diskPct = parseInt(String(dk[4]).replace("%", ""), 10) || 0
        }

        // TEMP
        root.tempText = (sections[4] || "—").trim() || "—"

        // NET
        var nw = (sections[5] || "").trim().split(/\s+/)
        var now = Date.now() / 1000
        if (nw.length >= 2) {
          var rx = parseFloat(nw[0]) || 0
          var tx = parseFloat(nw[1]) || 0
          if (root.prevTs > 0 && now > root.prevTs) {
            var dt = now - root.prevTs
            root.netRxText = ControlModel.formatSpeed((rx - root.prevRx) / dt)
            root.netTxText = ControlModel.formatSpeed((tx - root.prevTx) / dt)
          }
          root.prevRx = rx
          root.prevTx = tx
          root.prevTs = now
        }

        // TOP PROCS
        var pLines = (sections[6] || "").trim().split("\n")
        var list = []
        for (var p = 0; p < pLines.length; p++) {
          var pp = pLines[p].trim().split(/\s+/)
          if (pp.length >= 4) {
            list.push({
              pid: pp[0],
              cpu: pp[1] + "%",
              mem: pp[2] + "%",
              name: pp.slice(3).join(" ").slice(0, 26)
            })
          }
        }
        root.procs = list
      }
    }
  }

  Column {
    id: col
    width: root.width
    spacing: Style.space(10)

    // CPU + sparkline card
    Rectangle {
      width: parent.width
      height: Style.space(104)
      radius: Style.cornerRadius
      color: Util.alpha(Commons.Color.menu.text, 0.06)

      Column {
        anchors.fill: parent
        anchors.margins: Style.space(12)
        spacing: Style.space(8)

        Item {
          width: parent.width
          height: Style.space(22)

          Text {
            textFormat: Text.PlainText
            anchors.left: parent.left
            text: "󰻠  " + (root.ctx ? root.ctx.tStrings.t("sysmon.cpu") : "CPU") + "  " + root.cpuPct + "%"
            color: Commons.Color.menu.text
            font.family: Style.font.family
            font.pixelSize: Style.font.body
            font.bold: true
          }

          Text {
            textFormat: Text.PlainText
            anchors.right: parent.right
            text: "󰔏 " + root.tempText + "  ·  " + root.loadText
            color: Commons.Color.menu.text
            opacity: 0.72
            font.family: Style.font.family
            font.pixelSize: Style.font.caption
          }
        }

        // Sparkline bars
        Row {
          width: parent.width
          height: Style.space(48)
          spacing: Style.space(3)

          Repeater {
            model: root.cpuHistory.length
            delegate: Rectangle {
              required property int index
              width: (parent.width - parent.spacing * (root.cpuHistory.length - 1)) / root.cpuHistory.length
              height: Math.max(Style.space(3), (root.cpuHistory[index] / 100) * Style.space(48))
              radius: Style.space(2)
              anchors.bottom: parent.bottom
              color: root.cpuHistory[index] >= 80 ? "#ff6b6b" : Commons.Color.menu.selectedBackground
              opacity: 0.35 + (index / root.cpuHistory.length) * 0.65
            }
          }
        }
      }
    }

    // Memory & Disk side by side
    Row {
      width: parent.width
      spacing: Style.space(8)

      Rectangle {
        width: (parent.width - parent.spacing) / 2
        height: Style.space(66)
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
              text: "󰍛  " + (root.ctx ? root.ctx.tStrings.t("sysmon.memory") : "Memory")
              color: Commons.Color.menu.text
              font.family: Style.font.family
              font.pixelSize: Style.font.caption
              font.bold: true
            }
            Text {
              textFormat: Text.PlainText
              anchors.right: parent.right
              text: root.memPct + "%"
              color: Commons.Color.menu.text
              font.family: Style.font.menuFamily
              font.pixelSize: Style.font.caption
            }
          }

          Rectangle {
            width: parent.width
            height: Style.space(5)
            radius: height / 2
            color: Util.alpha(Commons.Color.menu.text, 0.14)
            Rectangle {
              height: parent.height
              radius: height / 2
              width: parent.width * (root.memPct / 100)
              color: Commons.Color.menu.selectedBackground
            }
          }

          Text {
            textFormat: Text.PlainText
            text: root.memDetail
            color: Commons.Color.menu.text
            opacity: 0.65
            font.family: Style.font.menuFamily
            font.pixelSize: Math.max(10, Style.font.caption - 1)
          }
        }
      }

      Rectangle {
        width: (parent.width - parent.spacing) / 2
        height: Style.space(66)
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
              text: "󰋊  " + (root.ctx ? root.ctx.tStrings.t("sysmon.disk") : "Disk (/)")
              color: Commons.Color.menu.text
              font.family: Style.font.family
              font.pixelSize: Style.font.caption
              font.bold: true
            }
            Text {
              textFormat: Text.PlainText
              anchors.right: parent.right
              text: root.diskPct + "%"
              color: Commons.Color.menu.text
              font.family: Style.font.menuFamily
              font.pixelSize: Style.font.caption
            }
          }

          Rectangle {
            width: parent.width
            height: Style.space(5)
            radius: height / 2
            color: Util.alpha(Commons.Color.menu.text, 0.14)
            Rectangle {
              height: parent.height
              radius: height / 2
              width: parent.width * (root.diskPct / 100)
              color: Commons.Color.menu.selectedBackground
            }
          }

          Text {
            textFormat: Text.PlainText
            text: root.diskDetail
            color: Commons.Color.menu.text
            opacity: 0.65
            font.family: Style.font.menuFamily
            font.pixelSize: Math.max(10, Style.font.caption - 1)
          }
        }
      }
    }

    // Network throughput bar
    Rectangle {
      width: parent.width
      height: Style.space(36)
      radius: Style.cornerRadius
      color: Util.alpha(Commons.Color.menu.text, 0.06)

      Row {
        anchors.centerIn: parent
        spacing: Style.space(28)

        Text {
          textFormat: Text.PlainText
          text: "↓ " + root.netRxText
          color: Commons.Color.menu.text
          font.family: Style.font.menuFamily
          font.pixelSize: Style.font.body
          font.bold: true
        }
        Text {
          textFormat: Text.PlainText
          text: "↑ " + root.netTxText
          color: Commons.Color.menu.text
          opacity: 0.85
          font.family: Style.font.menuFamily
          font.pixelSize: Style.font.body
          font.bold: true
        }
      }
    }

    // Top processes
    Text {
      textFormat: Text.PlainText
      text: root.ctx ? root.ctx.tStrings.t("sysmon.processes") : "Top Processes"
      color: Commons.Color.menu.text
      opacity: 0.6
      font.family: Style.font.menuFamily
      font.pixelSize: Style.font.caption
      font.bold: true
    }

    Column {
      width: parent.width
      spacing: Style.space(3)

      Repeater {
        model: root.procs
        delegate: Rectangle {
          required property var modelData
          width: parent.width
          height: Style.space(28)
          radius: Math.max(4, Style.cornerRadius - 2)
          color: Util.alpha(Commons.Color.menu.text, 0.04)

          Text {
            textFormat: Text.PlainText
            anchors.left: parent.left
            anchors.leftMargin: Style.space(10)
            anchors.verticalCenter: parent.verticalCenter
            text: modelData.name
            color: Commons.Color.menu.text
            font.family: Style.font.menuFamily
            font.pixelSize: Style.font.caption
          }

          Row {
            anchors.right: parent.right
            anchors.rightMargin: Style.space(10)
            anchors.verticalCenter: parent.verticalCenter
            spacing: Style.space(14)

            Text {
              textFormat: Text.PlainText
              text: "CPU " + modelData.cpu
              color: Commons.Color.menu.text
              opacity: 0.85
              font.family: Style.font.menuFamily
              font.pixelSize: Style.font.caption
            }
            Text {
              textFormat: Text.PlainText
              text: "MEM " + modelData.mem
              color: Commons.Color.menu.text
              opacity: 0.68
              font.family: Style.font.menuFamily
              font.pixelSize: Style.font.caption
            }
          }
        }
      }
    }
  }
}
