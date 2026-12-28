import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import "../ControlModel.js" as ControlModel

Item {
  id: root
  property var ctx: null

  property var items: []
  readonly property string homeDir: Quickshell.env("HOME") || ""
  readonly property string historyPath: (Quickshell.env("XDG_STATE_HOME") || (homeDir + "/.local/state")) + "/omarchy/notifications/history.json"

  function loadHistory(raw) {
    try {
      var arr = JSON.parse(String(raw || "[]"))
      if (!Array.isArray(arr)) { root.items = []; return }
      arr.sort(function(a, b) { return (Number(b.ts) || 0) - (Number(a.ts) || 0) })
      root.items = arr.slice(0, 40)
      if (root.ctx) root.ctx.notifCount = arr.length
    } catch (e) {
      root.items = []
    }
  }

  function clearAll() {
    histFile.setText("[]\n")
    root.items = []
    if (root.ctx) root.ctx.notifCount = 0
  }

  FileView {
    id: histFile
    path: root.historyPath
    watchChanges: false
    onLoaded: root.loadHistory(this.text())
    onLoadFailed: root.items = []
  }

  Column {
    anchors.fill: parent
    spacing: Style.space(10)

    // Controls row: DND + Clear All
    Item {
      width: parent.width
      height: Style.space(38)

      Rectangle {
        anchors.left: parent.left
        height: parent.height
        width: dndRow.implicitWidth + Style.space(22)
        radius: Style.cornerRadius
        color: root.ctx && root.ctx.dndOn
          ? Commons.Color.menu.selectedBackground
          : (dndArea.containsMouse ? Util.alpha(Commons.Color.menu.text, 0.14) : Util.alpha(Commons.Color.menu.text, 0.06))

        Row {
          id: dndRow
          anchors.centerIn: parent
          spacing: Style.space(6)

          Text {
            textFormat: Text.PlainText
            text: root.ctx && root.ctx.dndOn ? "󰂛" : "󰂚"
            color: root.ctx && root.ctx.dndOn ? Commons.Color.menu.selectedText : Commons.Color.menu.text
            font.family: Style.font.family
            font.pixelSize: Style.font.body
          }

          Text {
            textFormat: Text.PlainText
            text: root.ctx ? root.ctx.tStrings.t("notif.dnd") : "Do Not Disturb"
            color: root.ctx && root.ctx.dndOn ? Commons.Color.menu.selectedText : Commons.Color.menu.text
            font.family: Style.font.menuFamily
            font.pixelSize: Style.font.body
          }
        }

        MouseArea {
          id: dndArea
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: {
            if (!root.ctx) return
            root.ctx.dndOn = !root.ctx.dndOn
            root.ctx.runArgv(["omarchy", "toggle", "notification", "silencing"])
          }
        }
      }

      Rectangle {
        anchors.right: parent.right
        height: parent.height
        width: clrRow.implicitWidth + Style.space(20)
        radius: Style.cornerRadius
        visible: root.items.length > 0
        color: clrArea.containsMouse ? Util.alpha(Commons.Color.menu.text, 0.14) : Util.alpha(Commons.Color.menu.text, 0.06)

        Row {
          id: clrRow
          anchors.centerIn: parent
          spacing: Style.space(6)

          Text {
            textFormat: Text.PlainText
            text: "󰩺"
            color: Commons.Color.menu.text
            font.family: Style.font.family
            font.pixelSize: Style.font.body
          }

          Text {
            textFormat: Text.PlainText
            text: root.ctx ? root.ctx.tStrings.t("notif.clear") : "Clear All"
            color: Commons.Color.menu.text
            font.family: Style.font.menuFamily
            font.pixelSize: Style.font.body
          }
        }

        MouseArea {
          id: clrArea
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: root.clearAll()
        }
      }
    }

    // List
    ListView {
      width: parent.width
      height: parent.height - Style.space(48)
      model: root.items
      clip: true
      spacing: Style.space(6)
      boundsBehavior: Flickable.StopAtBounds

      delegate: Rectangle {
        required property var modelData
        width: parent.width
        height: nCol.implicitHeight + Style.space(18)
        radius: Style.cornerRadius
        color: Util.alpha(Commons.Color.menu.text, 0.05)

        Column {
          id: nCol
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.top: parent.top
          anchors.margins: Style.space(10)
          spacing: Style.space(3)

          Item {
            width: parent.width
            height: Style.space(16)

            Text {
              textFormat: Text.PlainText
              anchors.left: parent.left
              text: String(modelData.app || "Notification").slice(0, 28)
              color: Commons.Color.menu.text
              opacity: 0.58
              font.family: Style.font.menuFamily
              font.pixelSize: Math.max(10, Style.font.caption - 1)
              font.bold: true
            }

            Text {
              textFormat: Text.PlainText
              anchors.right: parent.right
              text: ControlModel.formatRelativeTime(modelData.ts)
              color: Commons.Color.menu.text
              opacity: 0.5
              font.family: Style.font.menuFamily
              font.pixelSize: Math.max(10, Style.font.caption - 1)
            }
          }

          Text {
            textFormat: Text.PlainText
            width: parent.width
            text: String(modelData.summary || "").slice(0, 100)
            color: Commons.Color.menu.text
            font.family: Style.font.menuFamily
            font.pixelSize: Style.font.body
            font.bold: true
            elide: Text.ElideRight
          }

          Text {
            textFormat: Text.PlainText
            width: parent.width
            visible: text.length > 0
            text: String(modelData.body || "").slice(0, 240)
            color: Commons.Color.menu.text
            opacity: 0.72
            font.family: Style.font.menuFamily
            font.pixelSize: Style.font.caption
            wrapMode: Text.WordWrap
            maximumLineCount: 3
            elide: Text.ElideRight
          }
        }
      }

      Text {
        anchors.centerIn: parent
        visible: root.items.length === 0
        textFormat: Text.PlainText
        text: root.ctx ? root.ctx.tStrings.t("notif.empty") : "No notifications"
        color: Commons.Color.menu.text
        opacity: 0.52
        font.family: Style.font.menuFamily
        font.pixelSize: Style.font.body
      }
    }
  }
}
