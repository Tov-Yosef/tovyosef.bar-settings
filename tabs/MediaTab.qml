import QtQuick
import qs.Commons
import qs.Commons as Commons
import "../ControlModel.js" as ControlModel

Item {
  id: root
  property var ctx: null

  readonly property var player: ctx ? ctx.activePlayer : null
  readonly property bool playing: !!(player && player.isPlaying)
  readonly property var players: ctx ? ctx.mprisPlayers : []

  property var eqLevels: [0.22, 0.4, 0.35, 0.55, 0.42, 0.65, 0.5, 0.72, 0.48, 0.6, 0.38, 0.52, 0.3, 0.44, 0.28, 0.2]
  property real posSec: 0
  property real lenSec: 0

  Timer {
    interval: 110
    repeat: true
    running: root.playing && !!(root.ctx && root.ctx.opened)
    onTriggered: {
      var next = []
      for (var i = 0; i < 16; i++) {
        var cur = root.eqLevels[i]
        var centerBias = 1.0 - Math.abs(i - 7.5) / 10.0
        var target = (0.18 + Math.random() * 0.78) * (0.6 + centerBias * 0.5)
        next.push(Math.max(0.1, Math.min(1.0, cur * 0.45 + target * 0.55)))
      }
      root.eqLevels = next
    }
  }

  Timer {
    interval: 1000
    repeat: true
    running: !!(root.player && root.ctx && root.ctx.opened)
    onTriggered: {
      if (!root.player) return
      root.posSec = Number(root.player.position || 0)
      root.lenSec = Number(root.player.length || 0)
    }
  }

  Column {
    anchors.fill: parent
    spacing: Style.space(14)

    // Album art + metadata card
    Rectangle {
      width: parent.width
      height: Style.space(156)
      radius: Style.cornerRadius
      color: Util.alpha(Commons.Color.menu.text, 0.06)

      Row {
        anchors.fill: parent
        anchors.margins: Style.space(14)
        spacing: Style.space(16)

        Rectangle {
          width: Style.space(128)
          height: width
          radius: Style.cornerRadius
          color: Util.alpha(Commons.Color.menu.text, 0.10)
          clip: true
          anchors.verticalCenter: parent.verticalCenter

          Image {
            anchors.fill: parent
            visible: !!(root.player && String(root.player.trackArtUrl || "").length > 0)
            source: visible ? String(root.player.trackArtUrl || "") : ""
            fillMode: Image.PreserveAspectCrop
            smooth: true
          }

          Text {
            textFormat: Text.PlainText
            anchors.centerIn: parent
            visible: !(root.player && String(root.player.trackArtUrl || "").length > 0)
            text: "󰎇"
            color: Commons.Color.menu.text
            opacity: 0.45
            font.family: Style.font.family
            font.pixelSize: Math.round(Style.font.heading * 2.5)
          }
        }

        Column {
          width: parent.width - Style.space(144)
          anchors.verticalCenter: parent.verticalCenter
          spacing: Style.space(6)

          Text {
            textFormat: Text.PlainText
            width: parent.width
            text: root.player && String(root.player.trackTitle || "").length > 0
              ? String(root.player.trackTitle)
              : (root.ctx ? root.ctx.tStrings.t("media.nothingPlaying") : "Nothing playing")
            color: Commons.Color.menu.text
            font.family: Style.font.menuFamily
            font.pixelSize: Style.font.heading
            font.bold: true
            wrapMode: Text.WordWrap
            maximumLineCount: 2
            elide: Text.ElideRight
          }

          Text {
            textFormat: Text.PlainText
            width: parent.width
            text: root.player && String(root.player.trackArtist || "").length > 0
              ? String(root.player.trackArtist)
              : (root.ctx ? root.ctx.tStrings.t("media.hint") : "")
            color: Commons.Color.menu.text
            opacity: 0.72
            font.family: Style.font.menuFamily
            font.pixelSize: Style.font.body
            elide: Text.ElideRight
          }

          Text {
            textFormat: Text.PlainText
            width: parent.width
            visible: text.length > 0
            text: root.player ? String(root.player.trackAlbum || "") : ""
            color: Commons.Color.menu.text
            opacity: 0.55
            font.family: Style.font.menuFamily
            font.pixelSize: Style.font.caption
            elide: Text.ElideRight
          }

          // Progress bar
          Column {
            visible: root.player && root.lenSec > 0
            width: parent.width
            spacing: Style.space(3)

            Rectangle {
              width: parent.width
              height: Style.space(5)
              radius: height / 2
              color: Util.alpha(Commons.Color.menu.text, 0.14)

              Rectangle {
                height: parent.height
                radius: height / 2
                width: root.lenSec > 0 ? Math.min(parent.width, parent.width * (root.posSec / root.lenSec)) : 0
                color: Commons.Color.menu.selectedBackground
              }
            }

            Item {
              width: parent.width
              height: Style.space(14)

              Text {
                textFormat: Text.PlainText
                anchors.left: parent.left
                text: ControlModel.formatDuration(root.posSec)
                color: Commons.Color.menu.text
                opacity: 0.55
                font.family: Style.font.menuFamily
                font.pixelSize: Math.max(10, Style.font.caption - 1)
              }

              Text {
                textFormat: Text.PlainText
                anchors.right: parent.right
                text: ControlModel.formatDuration(root.lenSec)
                color: Commons.Color.menu.text
                opacity: 0.55
                font.family: Style.font.menuFamily
                font.pixelSize: Math.max(10, Style.font.caption - 1)
              }
            }
          }
        }
      }
    }

    // Transport controls
    Row {
      anchors.horizontalCenter: parent.horizontalCenter
      spacing: Style.space(18)

      Repeater {
        model: [
          { icon: "󰒮", size: Style.space(42), act: "prev" },
          { icon: root.playing ? "󰏤" : "󰐊", size: Style.space(52), act: "toggle", primary: true },
          { icon: "󰒭", size: Style.space(42), act: "next" }
        ]
        delegate: Rectangle {
          required property var modelData
          width: modelData.size
          height: width
          radius: width / 2
          anchors.verticalCenter: parent.verticalCenter
          opacity: root.player ? 1 : 0.4
          color: modelData.primary
            ? Commons.Color.menu.selectedBackground
            : (tcArea.containsMouse ? Util.alpha(Commons.Color.menu.text, 0.16) : Util.alpha(Commons.Color.menu.text, 0.08))

          Text {
            textFormat: Text.PlainText
            anchors.centerIn: parent
            text: modelData.icon
            color: modelData.primary ? Commons.Color.menu.selectedText : Commons.Color.menu.text
            font.family: Style.font.family
            font.pixelSize: modelData.primary ? Math.round(Style.font.heading * 1.3) : Style.font.heading
          }

          MouseArea {
            id: tcArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: root.player ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: {
              if (!root.player) return
              if (modelData.act === "prev" && root.player.canGoPrevious) root.player.previous()
              else if (modelData.act === "next" && root.player.canGoNext) root.player.next()
              else if (modelData.act === "toggle") {
                if (root.player.canTogglePlaying) root.player.togglePlaying()
                else if (root.player.isPlaying && root.player.canPause) root.player.pause()
                else if (!root.player.isPlaying && root.player.canPlay) root.player.play()
              }
            }
          }
        }
      }
    }

    // Visual Equalizer Card
    Rectangle {
      width: parent.width
      height: Style.space(116)
      radius: Style.cornerRadius
      color: Util.alpha(Commons.Color.menu.text, 0.05)

      Text {
        textFormat: Text.PlainText
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.margins: Style.space(10)
        text: root.ctx ? root.ctx.tStrings.t("media.equalizer") : "Equalizer"
        color: Commons.Color.menu.text
        opacity: 0.55
        font.family: Style.font.menuFamily
        font.pixelSize: Style.font.caption
        font.bold: true
      }

      Row {
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Style.space(12)
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: Style.space(6)
        height: Style.space(70)

        Repeater {
          model: 16
          delegate: Rectangle {
            required property int index
            width: Math.max(Style.space(10), (parent.parent.width - Style.space(126)) / 16)
            height: Math.max(Style.space(6), (root.playing ? root.eqLevels[index] : 0.14) * Style.space(68))
            radius: Style.space(3)
            anchors.bottom: parent.bottom
            color: root.playing
              ? Commons.Color.menu.selectedBackground
              : Util.alpha(Commons.Color.menu.text, 0.25)

            Behavior on height {
              NumberAnimation { duration: Style.duration(100); easing.type: Easing.OutCubic }
            }
          }
        }
      }
    }

    // Active sources list (when >1 player)
    Row {
      visible: root.players && root.players.length > 0
      spacing: Style.space(6)

      Repeater {
        model: root.players
        delegate: Rectangle {
          required property var modelData
          height: Style.space(28)
          width: srcTxt.implicitWidth + Style.space(18)
          radius: height / 2
          color: modelData === root.player
            ? Commons.Color.menu.selectedBackground
            : Util.alpha(Commons.Color.menu.text, 0.08)

          Text {
            id: srcTxt
            textFormat: Text.PlainText
            anchors.centerIn: parent
            text: String(modelData.identity || modelData.desktopEntry || "Player").slice(0, 22)
            color: modelData === root.player ? Commons.Color.menu.selectedText : Commons.Color.menu.text
            font.family: Style.font.menuFamily
            font.pixelSize: Style.font.caption
          }
        }
      }
    }
  }
}
