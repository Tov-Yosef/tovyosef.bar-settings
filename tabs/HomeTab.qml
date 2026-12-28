import QtQuick
import qs.Commons
import qs.Commons as Commons
import "../../tovyosef.background" as Bg

Flickable {
  id: root
  property var ctx: null

  contentHeight: col.implicitHeight
  clip: true
  boundsBehavior: Flickable.StopAtBounds

  property string dateText: ""
  property string timeText: ""

  function updateNow() {
    var now = new Date()
    var loc = Qt.locale(Commons.I18n.formatLocale)
    dateText = now.toLocaleDateString(loc, "dddd, MMMM d")
    timeText = now.toLocaleTimeString(loc, "HH:mm")
  }

  Component.onCompleted: updateNow()

  Timer {
    interval: 15000
    repeat: true
    running: root.ctx ? root.ctx.opened : false
    onTriggered: root.updateNow()
  }

  component QuickTile: Rectangle {
    id: qt
    property string icon: ""
    property string label: ""
    property bool active: false
    signal clicked()

    height: Style.space(42)
    radius: Style.cornerRadius
    color: qt.active
      ? Commons.Color.menu.selectedBackground
      : (qtArea.containsMouse ? Util.alpha(Commons.Color.menu.text, 0.14) : Util.alpha(Commons.Color.menu.text, 0.06))

    Row {
      anchors.fill: parent
      anchors.leftMargin: Style.space(10)
      anchors.rightMargin: Style.space(8)
      spacing: Style.space(8)

      Text {
        textFormat: Text.PlainText
        text: qt.icon
        color: qt.active ? Commons.Color.menu.selectedText : Commons.Color.menu.text
        font.family: Style.font.family
        font.pixelSize: Style.font.subtitle
        anchors.verticalCenter: parent.verticalCenter
      }

      Text {
        textFormat: Text.PlainText
        width: parent.width - Style.space(28)
        text: qt.label
        color: qt.active ? Commons.Color.menu.selectedText : Commons.Color.menu.text
        font.family: Style.font.menuFamily
        font.pixelSize: Style.font.caption
        font.bold: qt.active
        elide: Text.ElideRight
        anchors.verticalCenter: parent.verticalCenter
      }
    }

    MouseArea {
      id: qtArea
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onClicked: qt.clicked()
    }
  }

  Column {
    id: col
    width: root.width
    spacing: Style.space(12)

    // Micro wallpaper hero card (user, user@machine, uptime, Omarchy, Hyprland)
    Rectangle {
      width: parent.width
      height: Style.space(106)
      radius: Style.cornerRadius
      color: Util.alpha(Commons.Color.menu.text, 0.08)
      clip: true

      Bg.ParallaxStudio {
        anchors.fill: parent
        active: !!(root.ctx && root.ctx.opened && root.ctx.activeTab === "home")
        speedMultiplier: 1.2
        opacity: 0.92
      }

      Rectangle {
        anchors.fill: parent
        gradient: Gradient {
          GradientStop { position: 0.0; color: Qt.rgba(0, 0, 0, 0.25) }
          GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.65) }
        }
      }

      Item {
        anchors.fill: parent
        anchors.margins: Style.space(14)

        Row {
          anchors.left: parent.left
          anchors.right: clockCol.left
          anchors.rightMargin: Style.space(10)
          anchors.verticalCenter: parent.verticalCenter
          spacing: Style.space(12)

          Rectangle {
            width: Style.space(52)
            height: width
            radius: width / 2
            color: Qt.rgba(1, 1, 1, 0.16)
            anchors.verticalCenter: parent.verticalCenter

            Text {
              textFormat: Text.PlainText
              anchors.centerIn: parent
              text: "󰀉"
              color: "#ffffff"
              font.family: Style.font.family
              font.pixelSize: Math.round(Style.font.heading * 1.6)
            }
          }

          Column {
            anchors.verticalCenter: parent.verticalCenter
            spacing: Style.space(2)
            width: parent.width - Style.space(66)

            Text {
              textFormat: Text.PlainText
              text: root.ctx ? root.ctx.userName : ""
              color: "#ffffff"
              font.family: Style.font.menuFamily
              font.pixelSize: Style.font.heading
              font.bold: true
            }

            Text {
              textFormat: Text.PlainText
              text: root.ctx ? (root.ctx.userName + (root.ctx.hostName ? "@" + root.ctx.hostName : "")) : ""
              color: Qt.rgba(1, 1, 1, 0.78)
              font.family: Style.font.menuFamily
              font.pixelSize: Style.font.caption
              elide: Text.ElideRight
              width: parent.width
            }

            Text {
              textFormat: Text.PlainText
              text: root.ctx && root.ctx.uptimeText ? root.ctx.tStrings.t("home.uptime").arg(root.ctx.uptimeText) : ""
              color: Qt.rgba(1, 1, 1, 0.72)
              font.family: Style.font.menuFamily
              font.pixelSize: Style.font.caption
            }

            Text {
              textFormat: Text.PlainText
              text: root.ctx ? (root.ctx.omarchyVersion + " · " + root.ctx.hyprlandVersion) : ""
              color: Qt.rgba(1, 1, 1, 0.68)
              font.family: Style.font.menuFamily
              font.pixelSize: Math.max(10, Style.font.caption - 1)
              elide: Text.ElideRight
              width: parent.width
            }
          }
        }

        Column {
          id: clockCol
          anchors.right: parent.right
          anchors.verticalCenter: parent.verticalCenter
          spacing: 1

          Text {
            textFormat: Text.PlainText
            anchors.right: parent.right
            text: root.timeText
            color: "#ffffff"
            font.family: Style.font.menuFamily
            font.pixelSize: Math.round(Style.font.heading * 1.45)
            font.bold: true
          }

          Text {
            textFormat: Text.PlainText
            anchors.right: parent.right
            text: root.dateText
            color: Qt.rgba(1, 1, 1, 0.76)
            font.family: Style.font.menuFamily
            font.pixelSize: Math.max(10, Style.font.caption - 1)
          }
        }
      }
    }

    // Mini audio player card
    Rectangle {
      width: parent.width
      height: Style.space(64)
      radius: Style.cornerRadius
      color: Util.alpha(Commons.Color.menu.text, 0.06)

      Row {
        anchors.left: parent.left
        anchors.right: miniBtns.left
        anchors.leftMargin: Style.space(12)
        anchors.rightMargin: Style.space(8)
        anchors.verticalCenter: parent.verticalCenter
        spacing: Style.space(10)

        Rectangle {
          width: Style.space(40)
          height: width
          radius: Math.max(4, Style.cornerRadius - 2)
          color: Util.alpha(Commons.Color.menu.text, 0.10)
          clip: true
          anchors.verticalCenter: parent.verticalCenter

          Image {
            anchors.fill: parent
            visible: root.ctx && root.ctx.activePlayer && String(root.ctx.activePlayer.trackArtUrl || "").length > 0
            source: visible ? String(root.ctx.activePlayer.trackArtUrl || "") : ""
            fillMode: Image.PreserveAspectCrop
          }

          Text {
            textFormat: Text.PlainText
            anchors.centerIn: parent
            visible: !(root.ctx && root.ctx.activePlayer && String(root.ctx.activePlayer.trackArtUrl || "").length > 0)
            text: "󰎇"
            color: Commons.Color.menu.text
            opacity: 0.65
            font.family: Style.font.family
            font.pixelSize: Style.font.heading
          }
        }

        Column {
          width: parent.width - Style.space(52)
          anchors.verticalCenter: parent.verticalCenter
          spacing: 1

          Text {
            textFormat: Text.PlainText
            width: parent.width
            text: root.ctx && root.ctx.activePlayer && String(root.ctx.activePlayer.trackTitle || "").length > 0
              ? String(root.ctx.activePlayer.trackTitle)
              : (root.ctx ? root.ctx.tStrings.t("home.nothingPlaying") : "Nothing playing")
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
            text: root.ctx && root.ctx.activePlayer ? String(root.ctx.activePlayer.trackArtist || "") : ""
            color: Commons.Color.menu.text
            opacity: 0.65
            font.family: Style.font.menuFamily
            font.pixelSize: Style.font.caption
            elide: Text.ElideRight
          }
        }
      }

      Row {
        id: miniBtns
        visible: !!(root.ctx && root.ctx.activePlayer)
        anchors.right: parent.right
        anchors.rightMargin: Style.space(10)
        anchors.verticalCenter: parent.verticalCenter
        spacing: Style.space(2)

        Repeater {
          model: [
            { icon: "󰒮", act: "prev" },
            { icon: root.ctx && root.ctx.activePlayer && root.ctx.activePlayer.isPlaying ? "󰏤" : "󰐊", act: "toggle" },
            { icon: "󰒭", act: "next" }
          ]
          delegate: Rectangle {
            required property var modelData
            width: Style.space(30)
            height: width
            radius: width / 2
            color: mbArea.containsMouse ? Util.alpha(Commons.Color.menu.text, 0.14) : "transparent"

            Text {
              textFormat: Text.PlainText
              anchors.centerIn: parent
              text: modelData.icon
              color: Commons.Color.menu.text
              font.family: Style.font.family
              font.pixelSize: Style.font.body
            }

            MouseArea {
              id: mbArea
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: {
                var p = root.ctx ? root.ctx.activePlayer : null
                if (!p) return
                if (modelData.act === "prev" && p.canGoPrevious) p.previous()
                else if (modelData.act === "next" && p.canGoNext) p.next()
                else if (modelData.act === "toggle") {
                  if (p.canTogglePlaying) p.togglePlaying()
                  else if (p.isPlaying && p.canPause) p.pause()
                  else if (!p.isPlaying && p.canPlay) p.play()
                }
              }
            }
          }
        }
      }

      MouseArea {
        anchors.left: parent.left
        anchors.right: miniBtns.left
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        cursorShape: Qt.PointingHandCursor
        onClicked: if (root.ctx) root.ctx.selectTab("media")
      }
    }

    // Quick toggles header
    Text {
      textFormat: Text.PlainText
      text: root.ctx ? root.ctx.tStrings.t("home.toggles") : "Quick Toggles"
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

      QuickTile {
        width: (parent.width - parent.spacing) / 2
        icon: "󰖔"
        label: root.ctx ? root.ctx.tStrings.t("toggle.nightlight") : "Night Light"
        active: !!(root.ctx && root.ctx.nightOn)
        onClicked: {
          if (!root.ctx) return
          root.ctx.nightOn = !root.ctx.nightOn
          root.ctx.runArgv(["omarchy", "toggle", "nightlight"])
        }
      }
      QuickTile {
        width: (parent.width - parent.spacing) / 2
        icon: "󰅶"
        label: root.ctx ? root.ctx.tStrings.t("toggle.stayAwake") : "Stay Awake"
        active: !!(root.ctx && root.ctx.stayAwakeOn)
        onClicked: {
          if (!root.ctx) return
          root.ctx.stayAwakeOn = !root.ctx.stayAwakeOn
          root.ctx.runArgv(["omarchy", "toggle", "idle", root.ctx.stayAwakeOn ? "stay-awake" : "allow-idle"])
        }
      }
      QuickTile {
        width: (parent.width - parent.spacing) / 2
        icon: root.ctx && root.ctx.dndOn ? "󰂛" : "󰂚"
        label: root.ctx ? root.ctx.tStrings.t("toggle.dnd") : "Do Not Disturb"
        active: !!(root.ctx && root.ctx.dndOn)
        onClicked: {
          if (!root.ctx) return
          root.ctx.dndOn = !root.ctx.dndOn
          root.ctx.runArgv(["omarchy", "toggle", "notification", "silencing"])
        }
      }
      QuickTile {
        width: (parent.width - parent.spacing) / 2
        icon: "󰃎"
        label: root.ctx ? root.ctx.tStrings.t("toggle.gaps") : "Window Gaps"
        active: !!(root.ctx && root.ctx.gapsOn)
        onClicked: {
          if (!root.ctx) return
          root.ctx.gapsOn = !root.ctx.gapsOn
          root.ctx.runArgv(["omarchy-hyprland-window-gaps-toggle"])
        }
      }
      QuickTile {
        width: (parent.width - parent.spacing) / 2
        icon: "󰤺"
        label: root.ctx ? root.ctx.tStrings.t("toggle.animations") : "Animations"
        active: !!(root.ctx && root.ctx.animOn)
        onClicked: {
          if (!root.ctx) return
          root.ctx.animOn = !root.ctx.animOn
          root.ctx.runArgv(["omarchy", "toggle", "animations", root.ctx.animOn ? "on" : "off"])
        }
      }
      QuickTile {
        width: (parent.width - parent.spacing) / 2
        icon: "󱕂"
        label: root.ctx ? root.ctx.tStrings.t("toggle.barBg").arg(root.ctx.barBg) : "Bar"
        active: false
        onClicked: {
          if (!root.ctx) return
          var order = ["none", "glassy", "opaque"]
          var next = order[(order.indexOf(root.ctx.barBg) + 1) % order.length]
          root.ctx.barBg = next
          root.ctx.runArgv(["omarchy", "bar", "background", next])
        }
      }
      QuickTile {
        width: (parent.width - parent.spacing) / 2
        icon: root.ctx && root.ctx.recordingOn ? "󰙦" : "󰻂"
        label: root.ctx
          ? (root.ctx.recordingOn ? root.ctx.tStrings.t("toggle.recordStop") : root.ctx.tStrings.t("toggle.record"))
          : "Screen Recording"
        active: !!(root.ctx && root.ctx.recordingOn)
        onClicked: {
          if (!root.ctx) return
          var stopping = root.ctx.recordingOn
          root.ctx.recordingOn = !stopping
          root.ctx.close()
          if (stopping) {
            root.ctx.runArgv(["omarchy-capture-screenrecording", "--stop-recording"])
          } else {
            root.ctx.runArgv(["omarchy-capture-screenrecording", "--with-desktop-audio"])
          }
        }
      }
      QuickTile {
        width: (parent.width - parent.spacing) / 2
        icon: "󰀤"
        label: root.ctx ? root.ctx.tStrings.t("toggle.reminder") : "Set Reminder"
        active: false
        onClicked: {
          if (!root.ctx) return
          root.ctx.close()
          root.ctx.runArgv(["omarchy-reminder", "-i"])
        }
      }
    }

    // Quick weather + dock strip
    Row {
      width: parent.width
      spacing: Style.space(6)

      QuickTile {
        width: (parent.width - parent.spacing) / 2
        icon: root.ctx && root.ctx.weatherData ? root.ctx.weatherData.glyph : "󰖕"
        label: root.ctx && root.ctx.weatherData
          ? (root.ctx.weatherData.tempF + "°F · " + root.ctx.weatherData.desc)
          : "Weather"
        active: false
        onClicked: if (root.ctx) root.ctx.selectTab("weather")
      }
      QuickTile {
        width: (parent.width - parent.spacing) / 2
        icon: "󰃎"
        label: root.ctx ? root.ctx.tStrings.t("toggle.dockVis").arg(root.ctx.dockVis) : "Dock"
        active: false
        onClicked: {
          if (!root.ctx) return
          var order = ["first-app", "always", "hidden", "off"]
          var next = order[(order.indexOf(root.ctx.dockVis) + 1) % order.length]
          root.ctx.dockVis = next
          root.ctx.runArgv(["omarchy", "dock", "visibility", next])
        }
      }
    }
  }
}
