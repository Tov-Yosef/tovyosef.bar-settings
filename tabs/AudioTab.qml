import QtQuick
import Quickshell.Services.Pipewire
import qs.Commons
import qs.Commons as Commons

Flickable {
  id: root
  property var ctx: null

  readonly property var sink: Pipewire.defaultAudioSink
  readonly property var source: Pipewire.defaultAudioSource
  readonly property var allNodes: Pipewire.nodes ? Pipewire.nodes.values : []
  readonly property var sinkList: {
    var out = []
    for (var i = 0; i < allNodes.length; i++) {
      var n = allNodes[i]
      if (n && n.isSink && !n.isStream && n.audio) out.push(n)
    }
    return out
  }
  readonly property var appStreams: {
    var out = []
    for (var i = 0; i < allNodes.length; i++) {
      var n = allNodes[i]
      if (n && n.isStream && n.audio && String(n.name || "").indexOf("output") < 0) out.push(n)
    }
    return out
  }

  contentHeight: col.implicitHeight
  clip: true
  boundsBehavior: Flickable.StopAtBounds

  component VolSlider: Item {
    id: vs
    property real value: 0
    property bool muted: false
    signal valueEdited(real val)

    height: Style.space(22)

    Rectangle {
      anchors.verticalCenter: parent.verticalCenter
      width: parent.width
      height: Style.space(6)
      radius: height / 2
      color: Util.alpha(Commons.Color.menu.text, 0.14)

      Rectangle {
        height: parent.height
        radius: height / 2
        width: parent.width * Math.max(0, Math.min(1, vs.value))
        color: vs.muted ? Util.alpha(Commons.Color.menu.text, 0.35) : Commons.Color.menu.selectedBackground
      }
    }

    Rectangle {
      anchors.verticalCenter: parent.verticalCenter
      x: Math.max(0, Math.min(parent.width - width, parent.width * Math.max(0, Math.min(1, vs.value)) - width / 2))
      width: Style.space(14)
      height: width
      radius: width / 2
      color: Commons.Color.menu.text
    }

    MouseArea {
      anchors.fill: parent
      cursorShape: Qt.PointingHandCursor
      onPressed: function(m) { vs.valueEdited(Math.max(0, Math.min(1, m.x / width))) }
      onPositionChanged: function(m) { if (pressed) vs.valueEdited(Math.max(0, Math.min(1, m.x / width))) }
    }
  }

  PwObjectTracker {
    objects: root.appStreams.concat(root.sink ? [root.sink] : []).concat(root.source ? [root.source] : [])
  }

  Column {
    id: col
    width: root.width
    spacing: Style.space(12)

    // Master Output
    Rectangle {
      width: parent.width
      height: Style.space(76)
      radius: Style.cornerRadius
      color: Util.alpha(Commons.Color.menu.text, 0.06)

      Column {
        anchors.fill: parent
        anchors.margins: Style.space(12)
        spacing: Style.space(8)

        Item {
          width: parent.width
          height: Style.space(24)

          Row {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            spacing: Style.space(8)

            Rectangle {
              width: Style.space(28)
              height: width
              radius: width / 2
              color: outMuteArea.containsMouse ? Util.alpha(Commons.Color.menu.text, 0.14) : "transparent"

              Text {
                textFormat: Text.PlainText
                anchors.centerIn: parent
                text: root.sink && root.sink.audio && root.sink.audio.muted ? "󰖁" : "󰕾"
                color: Commons.Color.menu.text
                font.family: Style.font.family
                font.pixelSize: Style.font.subtitle
              }

              MouseArea {
                id: outMuteArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: if (root.sink && root.sink.audio) root.sink.audio.muted = !root.sink.audio.muted
              }
            }

            Text {
              textFormat: Text.PlainText
              text: root.ctx ? root.ctx.tStrings.t("audio.output") : "Output Volume"
              color: Commons.Color.menu.text
              font.family: Style.font.menuFamily
              font.pixelSize: Style.font.body
              font.bold: true
              anchors.verticalCenter: parent.verticalCenter
            }
          }

          Text {
            textFormat: Text.PlainText
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            text: root.sink && root.sink.audio ? Math.round(root.sink.audio.volume * 100) + "%" : "—"
            color: Commons.Color.menu.text
            opacity: 0.78
            font.family: Style.font.menuFamily
            font.pixelSize: Style.font.body
          }
        }

        VolSlider {
          width: parent.width
          value: root.sink && root.sink.audio ? root.sink.audio.volume : 0
          muted: !!(root.sink && root.sink.audio && root.sink.audio.muted)
          onValueEdited: function(v) {
            if (root.sink && root.sink.audio) root.sink.audio.volume = v
          }
        }
      }
    }

    // Master Input
    Rectangle {
      width: parent.width
      height: Style.space(76)
      radius: Style.cornerRadius
      color: Util.alpha(Commons.Color.menu.text, 0.06)

      Column {
        anchors.fill: parent
        anchors.margins: Style.space(12)
        spacing: Style.space(8)

        Item {
          width: parent.width
          height: Style.space(24)

          Row {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            spacing: Style.space(8)

            Rectangle {
              width: Style.space(28)
              height: width
              radius: width / 2
              color: inMuteArea.containsMouse ? Util.alpha(Commons.Color.menu.text, 0.14) : "transparent"

              Text {
                textFormat: Text.PlainText
                anchors.centerIn: parent
                text: root.source && root.source.audio && root.source.audio.muted ? "󰍭" : "󰍬"
                color: Commons.Color.menu.text
                font.family: Style.font.family
                font.pixelSize: Style.font.subtitle
              }

              MouseArea {
                id: inMuteArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: if (root.source && root.source.audio) root.source.audio.muted = !root.source.audio.muted
              }
            }

            Text {
              textFormat: Text.PlainText
              text: root.ctx ? root.ctx.tStrings.t("audio.input") : "Input (Mic)"
              color: Commons.Color.menu.text
              font.family: Style.font.menuFamily
              font.pixelSize: Style.font.body
              font.bold: true
              anchors.verticalCenter: parent.verticalCenter
            }
          }

          Text {
            textFormat: Text.PlainText
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            text: root.source && root.source.audio ? Math.round(root.source.audio.volume * 100) + "%" : "—"
            color: Commons.Color.menu.text
            opacity: 0.78
            font.family: Style.font.menuFamily
            font.pixelSize: Style.font.body
          }
        }

        VolSlider {
          width: parent.width
          value: root.source && root.source.audio ? root.source.audio.volume : 0
          muted: !!(root.source && root.source.audio && root.source.audio.muted)
          onValueEdited: function(v) {
            if (root.source && root.source.audio) root.source.audio.volume = v
          }
        }
      }
    }

    // Output devices
    Text {
      visible: root.sinkList.length > 0
      textFormat: Text.PlainText
      text: root.ctx ? root.ctx.tStrings.t("audio.devices") : "Output Devices"
      color: Commons.Color.menu.text
      opacity: 0.6
      font.family: Style.font.menuFamily
      font.pixelSize: Style.font.caption
      font.bold: true
    }

    Column {
      width: parent.width
      spacing: Style.space(4)

      Repeater {
        model: root.sinkList
        delegate: Rectangle {
          required property var modelData
          readonly property bool isDefault: root.sink && modelData.id === root.sink.id
          width: parent.width
          height: Style.space(36)
          radius: Style.cornerRadius
          color: isDefault
            ? Commons.Color.menu.selectedBackground
            : (devArea.containsMouse ? Util.alpha(Commons.Color.menu.text, 0.12) : Util.alpha(Commons.Color.menu.text, 0.05))

          Text {
            textFormat: Text.PlainText
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: Style.space(12)
            anchors.rightMargin: Style.space(12)
            anchors.verticalCenter: parent.verticalCenter
            text: String(modelData.description || modelData.nickname || modelData.name || "Output").slice(0, 60)
            color: isDefault ? Commons.Color.menu.selectedText : Commons.Color.menu.text
            font.family: Style.font.menuFamily
            font.pixelSize: Style.font.body
            elide: Text.ElideRight
          }

          MouseArea {
            id: devArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: Pipewire.preferredDefaultAudioSink = modelData
          }
        }
      }
    }

    // Application streams
    Text {
      textFormat: Text.PlainText
      text: root.ctx ? root.ctx.tStrings.t("audio.apps") : "Application Volumes"
      color: Commons.Color.menu.text
      opacity: 0.6
      font.family: Style.font.menuFamily
      font.pixelSize: Style.font.caption
      font.bold: true
    }

    Text {
      visible: root.appStreams.length === 0
      textFormat: Text.PlainText
      text: root.ctx ? root.ctx.tStrings.t("audio.noApps") : "No active audio streams"
      color: Commons.Color.menu.text
      opacity: 0.5
      font.family: Style.font.menuFamily
      font.pixelSize: Style.font.body
    }

    Column {
      width: parent.width
      spacing: Style.space(6)

      Repeater {
        model: root.appStreams
        delegate: Rectangle {
          required property var modelData
          width: parent.width
          height: Style.space(62)
          radius: Style.cornerRadius
          color: Util.alpha(Commons.Color.menu.text, 0.05)

          Column {
            anchors.fill: parent
            anchors.margins: Style.space(10)
            spacing: Style.space(4)

            Item {
              width: parent.width
              height: Style.space(20)

              Text {
                textFormat: Text.PlainText
                anchors.left: parent.left
                anchors.right: pctTxt.left
                anchors.rightMargin: Style.space(8)
                text: {
                  var p = modelData.properties || {}
                  return String(p["application.name"] || modelData.description || modelData.name || "App").slice(0, 40)
                }
                color: Commons.Color.menu.text
                font.family: Style.font.menuFamily
                font.pixelSize: Style.font.body
                elide: Text.ElideRight
              }

              Text {
                id: pctTxt
                textFormat: Text.PlainText
                anchors.right: parent.right
                text: modelData.audio ? Math.round(modelData.audio.volume * 100) + "%" : "—"
                color: Commons.Color.menu.text
                opacity: 0.72
                font.family: Style.font.menuFamily
                font.pixelSize: Style.font.caption
              }
            }

            VolSlider {
              width: parent.width
              value: modelData.audio ? modelData.audio.volume : 0
              muted: !!(modelData.audio && modelData.audio.muted)
              onValueEdited: function(v) {
                if (modelData.audio) modelData.audio.volume = v
              }
            }
          }
        }
      }
    }
  }
}
