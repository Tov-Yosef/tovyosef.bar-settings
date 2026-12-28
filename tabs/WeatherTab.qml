import QtQuick
import qs.Commons
import qs.Commons as Commons

Flickable {
  id: root
  property var ctx: null
  readonly property var w: ctx ? ctx.weatherData : null

  contentHeight: col.implicitHeight
  clip: true
  boundsBehavior: Flickable.StopAtBounds

  Column {
    id: col
    width: root.width
    spacing: Style.space(12)

    // Current weather hero
    Rectangle {
      width: parent.width
      height: Style.space(126)
      radius: Style.cornerRadius
      color: Util.alpha(Commons.Color.menu.text, 0.06)

      Row {
        visible: !!root.w
        anchors.left: parent.left
        anchors.leftMargin: Style.space(18)
        anchors.verticalCenter: parent.verticalCenter
        spacing: Style.space(16)

        Text {
          textFormat: Text.PlainText
          text: root.w ? root.w.glyph : ""
          color: Commons.Color.menu.text
          font.family: Style.font.family
          font.pixelSize: Math.round(Style.font.heading * 2.8)
          anchors.verticalCenter: parent.verticalCenter
        }

        Column {
          anchors.verticalCenter: parent.verticalCenter
          spacing: 2

          Text {
            textFormat: Text.PlainText
            text: root.w ? root.w.tempF + "°F" : ""
            color: Commons.Color.menu.text
            font.family: Style.font.menuFamily
            font.pixelSize: Math.round(Style.font.heading * 2.0)
            font.bold: true
          }

          Text {
            textFormat: Text.PlainText
            text: root.w ? root.w.desc : ""
            color: Commons.Color.menu.text
            opacity: 0.82
            font.family: Style.font.menuFamily
            font.pixelSize: Style.font.body
          }

          Text {
            textFormat: Text.PlainText
            text: root.w ? (root.w.location + (root.w.region ? ", " + root.w.region : "")) : ""
            color: Commons.Color.menu.text
            opacity: 0.58
            font.family: Style.font.menuFamily
            font.pixelSize: Style.font.caption
          }
        }
      }

      Rectangle {
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.margins: Style.space(10)
        width: Style.space(28)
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
          onClicked: if (root.ctx) root.ctx.fetchWeather()
        }
      }

      Text {
        visible: !root.w
        anchors.centerIn: parent
        textFormat: Text.PlainText
        text: root.ctx && root.ctx.weatherFailed
          ? root.ctx.tStrings.t("weather.error")
          : (root.ctx ? root.ctx.tStrings.t("weather.loading") : "Loading…")
        color: Commons.Color.menu.text
        opacity: 0.65
        font.family: Style.font.menuFamily
        font.pixelSize: Style.font.body
      }
    }

    // Details row
    Row {
      visible: !!root.w
      width: parent.width
      spacing: Style.space(6)

      Repeater {
        model: root.w ? [
          { icon: "󰔏", label: root.ctx ? root.ctx.tStrings.t("weather.feelsLike").arg(root.w.feelsF + "°F") : root.w.feelsF + "°F" },
          { icon: "󰖎", label: root.w.humidity + "%" },
          { icon: "󰖝", label: root.w.windMph + " mph " + root.w.windDir },
          { icon: "󰖙", label: "UV " + root.w.uv }
        ] : []
        delegate: Rectangle {
          required property var modelData
          width: (parent.width - parent.spacing * 3) / 4
          height: Style.space(48)
          radius: Style.cornerRadius
          color: Util.alpha(Commons.Color.menu.text, 0.05)

          Column {
            anchors.centerIn: parent
            spacing: 2

            Text {
              textFormat: Text.PlainText
              anchors.horizontalCenter: parent.horizontalCenter
              text: modelData.icon
              color: Commons.Color.menu.text
              font.family: Style.font.family
              font.pixelSize: Style.font.body
            }

            Text {
              textFormat: Text.PlainText
              anchors.horizontalCenter: parent.horizontalCenter
              text: modelData.label
              color: Commons.Color.menu.text
              opacity: 0.85
              font.family: Style.font.menuFamily
              font.pixelSize: Math.max(10, Style.font.caption - 1)
            }
          }
        }
      }
    }

    // 3-Day Forecast
    Text {
      visible: !!(root.w && root.w.forecast && root.w.forecast.length > 0)
      textFormat: Text.PlainText
      text: root.ctx ? root.ctx.tStrings.t("weather.forecast") : "3-Day Forecast"
      color: Commons.Color.menu.text
      opacity: 0.6
      font.family: Style.font.menuFamily
      font.pixelSize: Style.font.caption
      font.bold: true
    }

    Column {
      visible: !!(root.w && root.w.forecast)
      width: parent.width
      spacing: Style.space(6)

      Repeater {
        model: root.w ? root.w.forecast : []
        delegate: Rectangle {
          required property var modelData
          width: parent.width
          height: Style.space(46)
          radius: Style.cornerRadius
          color: Util.alpha(Commons.Color.menu.text, 0.05)

          Row {
            anchors.left: parent.left
            anchors.leftMargin: Style.space(14)
            anchors.verticalCenter: parent.verticalCenter
            spacing: Style.space(12)

            Text {
              textFormat: Text.PlainText
              text: modelData.glyph
              color: Commons.Color.menu.text
              font.family: Style.font.family
              font.pixelSize: Style.font.heading
              anchors.verticalCenter: parent.verticalCenter
            }

            Column {
              anchors.verticalCenter: parent.verticalCenter
              spacing: 1

              Text {
                textFormat: Text.PlainText
                text: modelData.date
                color: Commons.Color.menu.text
                font.family: Style.font.menuFamily
                font.pixelSize: Style.font.body
                font.bold: true
              }

              Text {
                textFormat: Text.PlainText
                text: modelData.desc
                color: Commons.Color.menu.text
                opacity: 0.65
                font.family: Style.font.menuFamily
                font.pixelSize: Style.font.caption
              }
            }
          }

          Text {
            textFormat: Text.PlainText
            anchors.right: parent.right
            anchors.rightMargin: Style.space(14)
            anchors.verticalCenter: parent.verticalCenter
            text: modelData.maxF + "° / " + modelData.minF + "°"
            color: Commons.Color.menu.text
            font.family: Style.font.menuFamily
            font.pixelSize: Style.font.body
            font.bold: true
          }
        }
      }
    }
  }
}
