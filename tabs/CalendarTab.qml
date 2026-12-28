import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import "../../tovyosef.clock/Model.js" as ClockModel
import "../../tovyosef.clock/HebrewCalendar.js" as Heb
import "../../tovyosef.clock/JewishData.js" as JD

Flickable {
  id: root
  property var ctx: null

  contentHeight: col.implicitHeight
  clip: true
  boundsBehavior: Flickable.StopAtBounds

  // Live clock settings mirrored from ~/.config/omarchy/shell.json (tovyosef.clock entry)
  readonly property string homeDir: Quickshell.env("HOME") || ""
  readonly property string shellJsonPath: (Quickshell.env("XDG_CONFIG_HOME") || (homeDir + "/.config")) + "/omarchy/shell.json"

  property string calendarMode: "hebrew"
  property string scriptMode: "en"
  property string minhagId: "diaspora_breslov"
  property string locationId: "new_york"
  property real customLat: 40.7128
  property real customLon: -74.0060
  property string rolloverMode: "shkia"
  property bool use24hZmanim: true
  property bool showBreslovDates: true
  property bool showChatzotLayla: true
  property bool zmanimOpen: false

  readonly property bool isHebrewMode: calendarMode === "hebrew"
  readonly property bool isHebrewScript: scriptMode === "he"
  readonly property var activeMinhag: JD.getMinhag(minhagId)
  readonly property var activeLocationPreset: JD.getLocationPreset(locationId)
  readonly property real latitude: locationId === "custom" ? JD.parseCoordinate(customLat, -90, 90, 40.7128) : activeLocationPreset.lat
  readonly property real longitude: locationId === "custom" ? JD.parseCoordinate(customLon, -180, 180, -74.0060) : activeLocationPreset.lon
  readonly property string activeOmerNusach: activeMinhag.omerNusach || "ashk"

  property date today: new Date()
  readonly property string todayGregKey: ClockModel.keyForDate(today)
  readonly property var effHebrew: JD.effectiveHebrewDate(Heb, today, latitude, longitude, minhagId, rolloverMode)
  readonly property string todayHebKey: effHebrew.key

  property int viewHebYear: effHebrew.year
  property int viewHebMonth: effHebrew.month
  property int viewGregYear: today.getFullYear()
  property int viewGregMonth: today.getMonth()
  property int selectedRD: effHebrew.rd

  function loadClockPrefs(raw) {
    try {
      var cfg = JSON.parse(String(raw || "{}"))
      var center = cfg && cfg.bar && cfg.bar.layout && Array.isArray(cfg.bar.layout.center) ? cfg.bar.layout.center : []
      for (var i = 0; i < center.length; i++) {
        var entry = center[i]
        if (!entry || entry.id !== "tovyosef.clock") continue
        if (entry.calendarMode === "secular" || entry.calendarMode === "hebrew") root.calendarMode = entry.calendarMode
        if (entry.script === "he" || entry.script === "en") root.scriptMode = entry.script
        if (entry.minhag) root.minhagId = String(entry.minhag)
        if (entry.locationId) root.locationId = String(entry.locationId)
        if (typeof entry.customLat === "number") root.customLat = entry.customLat
        if (typeof entry.customLon === "number") root.customLon = entry.customLon
        if (entry.rolloverMode === "shkia" || entry.rolloverMode === "tzeit" || entry.rolloverMode === "midnight")
          root.rolloverMode = entry.rolloverMode
        if (typeof entry.use24hZmanim === "boolean") root.use24hZmanim = entry.use24hZmanim
        var m = JD.getMinhag(root.minhagId)
        root.showBreslovDates = typeof entry.showBreslovDates === "boolean" ? entry.showBreslovDates : (m.isBreslov === true)
        root.showChatzotLayla = typeof entry.showChatzotLayla === "boolean" ? entry.showChatzotLayla : (m.isBreslov === true)
        break
      }
      root.goToday()
    } catch (e) {}
  }

  FileView {
    id: shellCfgFile
    path: root.shellJsonPath
    watchChanges: false
    onLoaded: root.loadClockPrefs(this.text())
  }

  Timer {
    interval: 60000
    repeat: true
    running: !!(root.ctx && root.ctx.opened && root.ctx.activeTab === "calendar")
    onTriggered: root.today = new Date()
  }

  function stepMonth(delta) {
    if (root.isHebrewMode) {
      var next = Heb.stepHebrewMonth(root.viewHebYear, root.viewHebMonth, delta)
      root.viewHebYear = next.year
      root.viewHebMonth = next.month
    } else {
      var d = new Date(root.viewGregYear, root.viewGregMonth + delta, 1)
      root.viewGregYear = d.getFullYear()
      root.viewGregMonth = d.getMonth()
    }
  }

  function goToday() {
    root.today = new Date()
    root.viewHebYear = root.effHebrew.year
    root.viewHebMonth = root.effHebrew.month
    root.viewGregYear = root.today.getFullYear()
    root.viewGregMonth = root.today.getMonth()
    root.selectedRD = root.effHebrew.rd
  }

  readonly property var weekdayLabels: {
    var arr = []
    for (var i = 0; i < 7; i++) arr.push(Heb.weekdayShort(i, root.scriptMode))
    return arr
  }

  readonly property string heroPrimary: root.isHebrewMode
    ? Heb.formatHebrewDayMonth(root.effHebrew.day, root.effHebrew.month, root.effHebrew.year, root.scriptMode) + " " + Heb.formatHebrewYear(root.effHebrew.year, root.scriptMode)
    : Heb.formatGregorianLong(root.today.getFullYear(), root.today.getMonth(), root.today.getDate())

  readonly property string heroSecondary: {
    var base = root.isHebrewMode
      ? Heb.formatGregorianLong(root.today.getFullYear(), root.today.getMonth(), root.today.getDate())
      : Heb.formatHebrewDate(root.effHebrew.day, root.effHebrew.month, root.effHebrew.year, root.scriptMode)
    if (root.effHebrew.afterRollover) {
      var sfx = root.rolloverMode === "tzeit"
        ? (root.isHebrewScript ? "אחרי צאת הכוכבים" : "After nightfall")
        : (root.isHebrewScript ? "אחרי שקיעה" : "After sunset")
      return base + " · " + sfx
    }
    return base
  }

  readonly property string monthLabel: root.isHebrewMode
    ? Heb.formatHebrewMonthYear(root.viewHebMonth, root.viewHebYear, root.scriptMode)
    : (Heb.GREG_MONTH_NAMES_EN[root.viewGregMonth] + " " + root.viewGregYear)

  readonly property var todayParasha: JD.getParashaForRD(Heb, root.effHebrew.rd, root.activeMinhag.isIsrael, root.scriptMode)
  readonly property var todayDaf: JD.getDafYomi(Heb, root.effHebrew.rd, root.scriptMode)
  readonly property int todayOmer: JD.getOmerDay(root.effHebrew.year, root.effHebrew.month, root.effHebrew.day)
  readonly property var todayZmanim: JD.computeZmanim(
    Heb, root.today.getFullYear(), root.today.getMonth(), root.today.getDate(),
    root.latitude, root.longitude, root.minhagId, root.scriptMode,
    { showChatzotLayla: root.showChatzotLayla }
  )
  readonly property var nextZman: JD.getNextZman(root.todayZmanim, root.today.getTime())

  readonly property var flatDays: {
    var weeks = root.isHebrewMode
      ? Heb.hebrewMonthGrid(root.viewHebYear, root.viewHebMonth, 0, root.todayHebKey)
      : ClockModel.monthGrid(root.viewGregYear, root.viewGregMonth, 0, root.todayGregKey)
    var out = []
    for (var w = 0; w < weeks.length; w++) {
      var row = weeks[w].days
      for (var d = 0; d < row.length; d++) {
        var c = row[d]
        var rd, hy, hm, hd, gy, gm, gd
        if (root.isHebrewMode) {
          rd = c.rd; hy = c.hYear; hm = c.hMonth; hd = c.hDay; gy = c.gYear; gm = c.gMonth; gd = c.gDay
        } else {
          gy = c.year; gm = c.month; gd = c.day
          rd = Heb.gregorianToRD(gy, gm, gd)
          var hv = Heb.rdToHebrew(rd)
          hy = hv.year; hm = hv.month; hd = hv.day
        }
        var evs = JD.getJewishEvents(Heb, hy, hm, hd, root.activeMinhag.isIsrael, { showBreslov: root.showBreslovDates })
        var dotColor = ""
        for (var e = 0; e < evs.length; e++) {
          var cat = evs[e].category
          if (cat === "yomtov") { dotColor = "#f7768e"; break }
          if (cat === "fast" && !dotColor) dotColor = "#e0af68"
          else if (cat === "roshchodesh" && !dotColor) dotColor = "#7aa2f7"
          else if (cat === "breslov" && !dotColor) dotColor = "#bb9af7"
          else if (!dotColor) dotColor = "#73daca"
        }
        out.push({
          rd: rd,
          hy: hy, hm: hm, hd: hd,
          gy: gy, gm: gm, gd: gd,
          dow: c.weekday,
          inMonth: c.inMonth,
          isToday: c.today,
          isShabbat: c.weekday === 6,
          primary: root.isHebrewMode ? Heb.formatHebrewDay(hd, root.scriptMode) : String(gd),
          secondary: root.isHebrewMode ? String(gd) : Heb.formatHebrewDay(hd, root.scriptMode),
          dotColor: dotColor
        })
      }
    }
    return out
  }

  readonly property var selectedInfo: {
    var rd = root.selectedRD
    var h = Heb.rdToHebrew(rd)
    var g = Heb.rdToGregorian(rd)
    var dow = Heb.rdToWeekday(rd)
    var evs = JD.getJewishEvents(Heb, h.year, h.month, h.day, root.activeMinhag.isIsrael, { showBreslov: root.showBreslovDates })
    var labels = []
    var hasCandle = false
    var hasYomTov = false
    for (var i = 0; i < evs.length; i++) {
      labels.push(root.isHebrewScript ? evs[i].he : evs[i].en)
      if (evs[i].candleLighting) hasCandle = true
      if (evs[i].category === "yomtov") hasYomTov = true
    }
    var omer = JD.getOmerDay(h.year, h.month, h.day)
    var timeNote = ""
    if (dow === 5 || hasCandle) {
      var cz = JD.computeZmanim(Heb, g.year, g.month, g.day, root.latitude, root.longitude, root.minhagId, root.scriptMode)
      if (isFinite(cz.candleLightingMs)) timeNote = (root.isHebrewScript ? "נרות: " : "Candles: ") + JD.formatTimeShort(new Date(cz.candleLightingMs), root.use24hZmanim)
    } else if (dow === 6 || hasYomTov) {
      var hz = JD.computeZmanim(Heb, g.year, g.month, g.day, root.latitude, root.longitude, root.minhagId, root.scriptMode)
      if (isFinite(hz.tzeitMs)) timeNote = (root.isHebrewScript ? "הבדלה: " : "Havdalah: ") + JD.formatTimeShort(new Date(hz.tzeitMs), root.use24hZmanim)
    }
    return {
      heb: Heb.formatHebrewDate(h.day, h.month, h.year, root.scriptMode),
      greg: Heb.formatGregorianLong(g.year, g.month, g.day),
      events: labels.join(" · "),
      omer: omer > 0 ? JD.formatOmer(omer, root.activeOmerNusach, root.scriptMode) : "",
      timeNote: timeNote
    }
  }

  Column {
    id: col
    width: root.width
    spacing: Style.space(8)

    // Hero card: Effective Hebrew date + toggles
    Rectangle {
      width: parent.width
      height: Style.space(58)
      radius: Style.cornerRadius
      color: Util.alpha(Commons.Color.menu.text, 0.06)

      Column {
        anchors.left: parent.left
        anchors.right: toggleRow.left
        anchors.leftMargin: Style.space(12)
        anchors.rightMargin: Style.space(8)
        anchors.verticalCenter: parent.verticalCenter
        spacing: 2

        Text {
          textFormat: Text.PlainText
          width: parent.width
          text: root.heroPrimary
          color: Commons.Color.menu.text
          font.family: Style.font.menuFamily
          font.pixelSize: Style.font.subtitle
          font.bold: true
          elide: Text.ElideRight
        }

        Text {
          textFormat: Text.PlainText
          width: parent.width
          text: root.heroSecondary
          color: Commons.Color.menu.text
          opacity: 0.68
          font.family: Style.font.menuFamily
          font.pixelSize: Style.font.caption
          elide: Text.ElideRight
        }
      }

      Row {
        id: toggleRow
        anchors.right: parent.right
        anchors.rightMargin: Style.space(10)
        anchors.verticalCenter: parent.verticalCenter
        spacing: Style.space(4)

        Rectangle {
          height: Style.space(26)
          width: Style.space(40)
          radius: Style.cornerRadius
          color: root.isHebrewMode ? Commons.Color.menu.selectedBackground : Util.alpha(Commons.Color.menu.text, 0.10)

          Text {
            textFormat: Text.PlainText
            anchors.centerIn: parent
            text: root.isHebrewMode ? "Heb" : "Sec"
            color: root.isHebrewMode ? Commons.Color.menu.selectedText : Commons.Color.menu.text
            font.family: Style.font.menuFamily
            font.pixelSize: Math.max(10, Style.font.caption - 1)
            font.bold: true
          }

          MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: root.calendarMode = root.isHebrewMode ? "secular" : "hebrew"
          }
        }

        Rectangle {
          height: Style.space(26)
          width: Style.space(34)
          radius: Style.cornerRadius
          color: root.isHebrewScript ? Commons.Color.menu.selectedBackground : Util.alpha(Commons.Color.menu.text, 0.10)

          Text {
            textFormat: Text.PlainText
            anchors.centerIn: parent
            text: root.isHebrewScript ? "עב" : "EN"
            color: root.isHebrewScript ? Commons.Color.menu.selectedText : Commons.Color.menu.text
            font.family: Style.font.menuFamily
            font.pixelSize: Math.max(10, Style.font.caption - 1)
            font.bold: true
          }

          MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: root.scriptMode = root.isHebrewScript ? "en" : "he"
          }
        }
      }
    }

    // Today's Jewish context pills (Parasha, Daf Yomi, Next Zman)
    Flow {
      width: parent.width
      spacing: Style.space(5)

      Repeater {
        model: {
          var list = []
          if (root.todayParasha && root.todayParasha.text) list.push(root.todayParasha.text)
          if (root.todayDaf && root.todayDaf.text) list.push((root.isHebrewScript ? "דף: " : "Daf: ") + root.todayDaf.text)
          if (root.todayOmer > 0) list.push(JD.formatOmer(root.todayOmer, root.activeOmerNusach, root.scriptMode))
          if (root.nextZman) list.push((root.isHebrewScript ? root.nextZman.he : root.nextZman.en) + " " + root.nextZman.time + " (" + JD.formatCountdown(root.nextZman.minsLeft, root.scriptMode) + ")")
          return list
        }
        delegate: Rectangle {
          required property string modelData
          height: Style.space(22)
          width: chipTxt.implicitWidth + Style.space(14)
          radius: height / 2
          color: Util.alpha(Commons.Color.menu.text, 0.07)

          Text {
            id: chipTxt
            textFormat: Text.PlainText
            anchors.centerIn: parent
            text: modelData
            color: Commons.Color.menu.text
            opacity: 0.88
            font.family: Style.font.menuFamily
            font.pixelSize: Math.max(10, Style.font.caption - 1)
          }
        }
      }
    }

    // Month header + navigation
    Item {
      width: parent.width
      height: Style.space(28)

      Text {
        textFormat: Text.PlainText
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        text: root.monthLabel
        color: Commons.Color.menu.text
        font.family: Style.font.menuFamily
        font.pixelSize: Style.font.subtitle
        font.bold: true
      }

      Row {
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        spacing: Style.space(4)

        Rectangle {
          height: Style.space(24)
          width: tTxt.implicitWidth + Style.space(14)
          radius: Style.cornerRadius
          color: tArea.containsMouse ? Util.alpha(Commons.Color.menu.text, 0.14) : Util.alpha(Commons.Color.menu.text, 0.06)

          Text {
            id: tTxt
            textFormat: Text.PlainText
            anchors.centerIn: parent
            text: root.isHebrewScript ? "היום" : "Today"
            color: Commons.Color.menu.text
            font.family: Style.font.menuFamily
            font.pixelSize: Math.max(10, Style.font.caption - 1)
          }

          MouseArea {
            id: tArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.goToday()
          }
        }

        Rectangle {
          width: Style.space(24)
          height: width
          radius: Style.cornerRadius
          color: pArea.containsMouse ? Util.alpha(Commons.Color.menu.text, 0.14) : Util.alpha(Commons.Color.menu.text, 0.06)

          Text {
            textFormat: Text.PlainText
            anchors.centerIn: parent
            text: "󰅁"
            color: Commons.Color.menu.text
            font.family: Style.font.family
            font.pixelSize: Style.font.caption
          }

          MouseArea {
            id: pArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.stepMonth(-1)
          }
        }

        Rectangle {
          width: Style.space(24)
          height: width
          radius: Style.cornerRadius
          color: nArea.containsMouse ? Util.alpha(Commons.Color.menu.text, 0.14) : Util.alpha(Commons.Color.menu.text, 0.06)

          Text {
            textFormat: Text.PlainText
            anchors.centerIn: parent
            text: "󰅂"
            color: Commons.Color.menu.text
            font.family: Style.font.family
            font.pixelSize: Style.font.caption
          }

          MouseArea {
            id: nArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.stepMonth(1)
          }
        }
      }
    }

    // Weekday row
    Grid {
      width: parent.width
      columns: 7

      Repeater {
        model: root.weekdayLabels
        delegate: Item {
          required property int index
          required property string modelData
          width: parent.width / 7
          height: Style.space(18)

          Text {
            textFormat: Text.PlainText
            anchors.centerIn: parent
            text: modelData
            color: index === 6 ? Commons.Color.menu.selectedBackground : Commons.Color.menu.text
            opacity: index === 6 ? 0.95 : 0.55
            font.family: Style.font.menuFamily
            font.pixelSize: Math.max(9, Style.font.caption - 2)
            font.bold: true
          }
        }
      }
    }

    // 6x7 Hebrew-first day grid
    Grid {
      width: parent.width
      columns: 7
      rowSpacing: Style.space(2)

      Repeater {
        model: root.flatDays
        delegate: Item {
          required property var modelData
          readonly property bool isSel: modelData.rd === root.selectedRD
          width: parent.width / 7
          height: Style.space(38)

          Rectangle {
            anchors.fill: parent
            anchors.margins: Style.space(1)
            radius: Math.max(4, Style.cornerRadius - 2)
            color: modelData.isToday
              ? Commons.Color.menu.selectedBackground
              : (isSel ? Util.alpha(Commons.Color.menu.selectedBackground, 0.22)
              : (dArea.containsMouse ? Util.alpha(Commons.Color.menu.text, 0.10) : (modelData.isShabbat ? Util.alpha(Commons.Color.menu.text, 0.03) : "transparent")))

            Column {
              anchors.centerIn: parent
              spacing: 0

              Text {
                textFormat: Text.PlainText
                anchors.horizontalCenter: parent.horizontalCenter
                text: modelData.primary
                color: modelData.isToday ? Commons.Color.menu.selectedText : Commons.Color.menu.text
                opacity: modelData.isToday ? 1 : (modelData.inMonth ? 0.95 : 0.32)
                font.family: Style.font.menuFamily
                font.pixelSize: Style.font.body
                font.bold: modelData.isToday || isSel
              }

              Text {
                textFormat: Text.PlainText
                anchors.horizontalCenter: parent.horizontalCenter
                text: modelData.secondary
                color: modelData.isToday ? Commons.Color.menu.selectedText : Commons.Color.menu.text
                opacity: modelData.isToday ? 0.8 : (modelData.inMonth ? 0.45 : 0.2)
                font.family: Style.font.menuFamily
                font.pixelSize: Math.max(8, Style.font.caption - 3)
              }
            }

            Rectangle {
              visible: modelData.dotColor.length > 0
              anchors.bottom: parent.bottom
              anchors.bottomMargin: Style.space(2)
              anchors.horizontalCenter: parent.horizontalCenter
              width: Style.space(4)
              height: width
              radius: width / 2
              color: modelData.isToday ? Commons.Color.menu.selectedText : modelData.dotColor
            }
          }

          MouseArea {
            id: dArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.selectedRD = modelData.rd
          }
        }
      }
    }

    // Selected-day detail bar
    Rectangle {
      width: parent.width
      height: selCol.implicitHeight + Style.space(12)
      radius: Style.cornerRadius
      color: Util.alpha(Commons.Color.menu.text, 0.05)

      Column {
        id: selCol
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: Style.space(8)
        spacing: 2

        Item {
          width: parent.width
          height: Style.space(16)

          Text {
            textFormat: Text.PlainText
            anchors.left: parent.left
            text: root.selectedInfo.heb + "  ·  " + root.selectedInfo.greg
            color: Commons.Color.menu.text
            font.family: Style.font.menuFamily
            font.pixelSize: Math.max(10, Style.font.caption - 1)
            font.bold: true
          }

          Text {
            textFormat: Text.PlainText
            anchors.right: parent.right
            visible: root.selectedInfo.timeNote.length > 0
            text: root.selectedInfo.timeNote
            color: Commons.Color.menu.selectedBackground
            font.family: Style.font.menuFamily
            font.pixelSize: Math.max(10, Style.font.caption - 1)
            font.bold: true
          }
        }

        Text {
          textFormat: Text.PlainText
          visible: root.selectedInfo.events.length > 0
          width: parent.width
          text: root.selectedInfo.events
          color: Commons.Color.menu.text
          opacity: 0.78
          font.family: Style.font.menuFamily
          font.pixelSize: Math.max(10, Style.font.caption - 1)
          elide: Text.ElideRight
        }

        Text {
          textFormat: Text.PlainText
          visible: root.selectedInfo.omer.length > 0
          width: parent.width
          text: root.selectedInfo.omer
          color: Commons.Color.menu.text
          opacity: 0.72
          font.family: Style.font.menuFamily
          font.pixelSize: Math.max(10, Style.font.caption - 1)
        }
      }
    }

    // Expandable Zmanim schedule toggle
    Rectangle {
      width: parent.width
      height: Style.space(30)
      radius: Style.cornerRadius
      color: zArea.containsMouse ? Util.alpha(Commons.Color.menu.text, 0.12) : Util.alpha(Commons.Color.menu.text, 0.05)

      Text {
        textFormat: Text.PlainText
        anchors.left: parent.left
        anchors.leftMargin: Style.space(10)
        anchors.verticalCenter: parent.verticalCenter
        text: (root.isHebrewScript ? "זמנים · " : "Zmanim · ") + (root.isHebrewScript ? root.activeMinhag.labelHe : root.activeMinhag.label)
        color: Commons.Color.menu.text
        opacity: 0.85
        font.family: Style.font.menuFamily
        font.pixelSize: Math.max(10, Style.font.caption - 1)
        font.bold: true
      }

      Text {
        textFormat: Text.PlainText
        anchors.right: parent.right
        anchors.rightMargin: Style.space(10)
        anchors.verticalCenter: parent.verticalCenter
        text: root.zmanimOpen ? "▴" : "▾"
        color: Commons.Color.menu.text
        opacity: 0.7
        font.family: Style.font.menuFamily
        font.pixelSize: Style.font.caption
      }

      MouseArea {
        id: zArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.zmanimOpen = !root.zmanimOpen
      }
    }

    Grid {
      visible: root.zmanimOpen && !!(root.todayZmanim && root.todayZmanim.items)
      width: parent.width
      columns: 2
      spacing: Style.space(4)

      Repeater {
        model: root.todayZmanim && root.todayZmanim.items ? root.todayZmanim.items : []
        delegate: Rectangle {
          required property var modelData
          width: (parent.width - parent.spacing) / 2
          height: Style.space(26)
          radius: Math.max(4, Style.cornerRadius - 2)
          color: root.nextZman && modelData.id === root.nextZman.id
            ? Util.alpha(Commons.Color.menu.selectedBackground, 0.25)
            : Util.alpha(Commons.Color.menu.text, 0.04)

          Text {
            textFormat: Text.PlainText
            anchors.left: parent.left
            anchors.leftMargin: Style.space(8)
            anchors.verticalCenter: parent.verticalCenter
            text: root.isHebrewScript ? modelData.he : modelData.en
            color: Commons.Color.menu.text
            opacity: 0.8
            font.family: Style.font.menuFamily
            font.pixelSize: Math.max(10, Style.font.caption - 1)
            elide: Text.ElideRight
            width: parent.width - Style.space(58)
          }

          Text {
            textFormat: Text.PlainText
            anchors.right: parent.right
            anchors.rightMargin: Style.space(8)
            anchors.verticalCenter: parent.verticalCenter
            text: modelData.time
            color: Commons.Color.menu.text
            font.family: Style.font.menuFamily
            font.pixelSize: Math.max(10, Style.font.caption - 1)
            font.bold: true
          }
        }
      }
    }
  }
}
