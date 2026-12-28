import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "ControlModel.js" as ControlModel

Item {
  id: root

  property string omarchyPath: Quickshell.env("OMARCHY_PATH")
  property var shell: null
  property var manifest: null

  Commons.Translations {
    id: strings
    directory: Qt.resolvedUrl("i18n")
  }

  // Expose strings & helper ref cleanly to loaded tab components
  readonly property var tStrings: strings
  readonly property string homeDir: Quickshell.env("HOME") || ""
  readonly property string userName: String(Quickshell.env("USER") || "user").slice(0, 24)
  readonly property string bgSymlinkPath: (Quickshell.env("XDG_STATE_HOME") || (root.homeDir + "/.local/state")) + "/omarchy/current/background"
  property string hostName: ""
  property string omarchyVersion: "Omarchy"
  property string hyprlandVersion: "Hyprland"
  property string uptimeText: ""

  property bool opened: false
  property string activeTab: "home"
  property string hoveredRailId: ""
  property real hoveredRailY: 0

  // Anchor coordinates passed by Bar right-click so card opens right beneath the click
  property real anchorX: -1
  property real anchorY: -1
  property string barPos: "top"
  property int barThickness: Style.space(34)
  readonly property int edgeMargin: Style.space(10)
  readonly property int barGap: Style.space(6)

  // Shared toggle states (polled on open + updated optimistically)
  property bool nightOn: false
  property bool stayAwakeOn: false
  property bool dndOn: false
  property bool gapsOn: true
  property bool animOn: true
  property bool recordingOn: false
  property string barBg: "none"
  property string dockVis: "first-app"

  // Shared MPRIS active player (used by Home + Media tabs)
  readonly property var mprisPlayers: Mpris.players ? Mpris.players.values : []
  readonly property var activePlayer: {
    var list = mprisPlayers
    if (!list || list.length === 0) return null
    for (var i = 0; i < list.length; i++) {
      if (list[i] && list[i].isPlaying) return list[i]
    }
    for (var j = 0; j < list.length; j++) {
      if (list[j] && (String(list[j].trackTitle || "").length > 0 || list[j].canControl)) return list[j]
    }
    return null
  }

  // Shared weather cache (fetched on open if stale, or manually refreshed)
  property var weatherData: null
  property bool weatherLoading: false
  property bool weatherFailed: false
  property double weatherFetchedAt: 0
  property var weatherXhr: null

  // Notification unread count (quick badge on bell icon)
  property int notifCount: 0

  readonly property var tabDefs: [
    { id: "home", icon: "󰋜", labelKey: "tab.home", file: "tabs/HomeTab.qml" },
    { id: "media", icon: "󰎇", labelKey: "tab.media", file: "tabs/MediaTab.qml" },
    { id: "audio", icon: "󰕾", labelKey: "tab.audio", file: "tabs/AudioTab.qml" },
    { id: "monitor", icon: "󰍹", labelKey: "tab.monitor", file: "tabs/MonitorTab.qml" },
    { id: "sysmon", icon: "󰄪", labelKey: "tab.sysmon", file: "tabs/SysMonTab.qml" },
    { id: "power", icon: "󰂄", labelKey: "tab.power", file: "tabs/PowerTab.qml" },
    { id: "network", icon: "󰖩", labelKey: "tab.network", file: "tabs/NetworkTab.qml" },
    { id: "bluetooth", icon: "󰂯", labelKey: "tab.bluetooth", file: "tabs/BluetoothTab.qml" },
    { id: "weather", icon: "󰖕", labelKey: "tab.weather", file: "tabs/WeatherTab.qml" },
    { id: "calendar", icon: "󰸗", labelKey: "tab.calendar", file: "tabs/CalendarTab.qml" },
    { id: "notifications", icon: "󰂚", labelKey: "tab.notifications", file: "tabs/NotificationsTab.qml" }
  ]

  readonly property var currentTabDef: {
    for (var i = 0; i < tabDefs.length; i++) {
      if (tabDefs[i].id === activeTab) return tabDefs[i]
    }
    return tabDefs[0]
  }

  readonly property int railWidth: Style.space(52)
  readonly property int borderWidth: Math.max(1, Style.space(2))
  readonly property int contentPadding: Style.spacing.panelPadding
  readonly property int cardWidth: Math.min(panel.width - Style.space(24), Style.space(560))
  readonly property int cardHeight: Math.min(panel.height - Style.space(64), Style.space(540))

  // IPC lifecycle
  function open(payloadJson) {
    var payload = ({})
    try { payload = JSON.parse(payloadJson || "{}") } catch (e) { payload = ({}) }
    if (typeof payload.anchorX === "number" && isFinite(payload.anchorX)) root.anchorX = payload.anchorX
    else root.anchorX = -1
    if (typeof payload.anchorY === "number" && isFinite(payload.anchorY)) root.anchorY = payload.anchorY
    else root.anchorY = -1
    if (payload.barPosition === "top" || payload.barPosition === "bottom" || payload.barPosition === "left" || payload.barPosition === "right")
      root.barPos = payload.barPosition
    if (typeof payload.barSize === "number" && payload.barSize > 0)
      root.barThickness = Math.round(payload.barSize)
    if (payload.tab) {
      var found = false
      for (var i = 0; i < tabDefs.length; i++) {
        if (tabDefs[i].id === payload.tab) { found = true; break }
      }
      root.activeTab = found ? String(payload.tab) : "home"
    } else {
      root.activeTab = "home"
    }
    root.hoveredRailId = ""
    root.refreshSummary()
    if (!root.weatherData || (Date.now() - root.weatherFetchedAt > 900000)) root.fetchWeather()
    root.opened = true
    Qt.callLater(function() { keyCatcher.forceActiveFocus() })
  }

  function close() {
    root.opened = false
    root.hoveredRailId = ""
  }

  function toggle() {
    if (root.opened) root.close()
    else root.open("{}")
  }

  function refresh() {
    root.refreshSummary()
    return "ok"
  }

  function ping() { return "ok" }

  function selectTab(tabId) {
    root.activeTab = tabId
    if (tabId === "weather" && (!root.weatherData || Date.now() - root.weatherFetchedAt > 300000)) {
      root.fetchWeather()
    }
    keyCatcher.forceActiveFocus()
  }

  function cycleTab(dir) {
    var idx = 0
    for (var i = 0; i < tabDefs.length; i++) {
      if (tabDefs[i].id === root.activeTab) { idx = i; break }
    }
    var next = (idx + dir + tabDefs.length) % tabDefs.length
    root.selectTab(tabDefs[next].id)
  }

  function runArgv(argv) {
    Quickshell.execDetached(argv)
  }

  function refreshSummary() {
    if (!summaryProc.running) summaryProc.running = true
  }

  function fetchWeather() {
    if (weatherXhr) {
      try { weatherXhr.abort() } catch (e) {}
      weatherXhr = null
    }
    root.weatherLoading = true
    root.weatherFailed = false
    var xhr = new XMLHttpRequest()
    weatherXhr = xhr
    weatherTimeout.restart()
    xhr.onreadystatechange = function() {
      if (xhr.readyState !== XMLHttpRequest.DONE) return
      weatherTimeout.stop()
      if (weatherXhr === xhr) weatherXhr = null
      root.weatherLoading = false
      if (xhr.status !== 200) { root.weatherFailed = true; return }
      var parsed = ControlModel.parseWeatherJson(String(xhr.responseText || ""))
      if (!parsed) { root.weatherFailed = true; return }
      root.weatherData = parsed
      root.weatherFetchedAt = Date.now()
    }
    xhr.open("GET", "https://wttr.in/?format=j1", true)
    xhr.send()
  }

  Timer {
    id: weatherTimeout
    interval: 6000
    repeat: false
    onTriggered: {
      if (root.weatherXhr) {
        try { root.weatherXhr.abort() } catch (e) {}
        root.weatherXhr = null
      }
      root.weatherLoading = false
      root.weatherFailed = true
    }
  }

  Process {
    id: summaryProc
    command: [
      "bash", "-lc",
      "printf 'host=%s\\n' \"$(hostname 2>/dev/null)\"; " +
      "printf 'uptime=%s\\n' \"$(cut -d' ' -f1 /proc/uptime 2>/dev/null)\"; " +
      "printf 'omarchy=%s\\n' \"$(pacman -Q omarchy 2>/dev/null | awk '{print $2}')\"; " +
      "printf 'hypr=%s\\n' \"$(hyprctl version 2>/dev/null | awk 'NR==1{print $2}')\"; " +
      "printf 'barBg=%s\\n' \"$(omarchy bar background 2>/dev/null)\"; " +
      "printf 'dockVis=%s\\n' \"$(omarchy dock visibility 2>/dev/null)\"; " +
      "omarchy toggle nightlight --status 2>/dev/null | grep -q '\"enabled\":true' && echo 'night=1' || echo 'night=0'; " +
      "omarchy toggle idle status 2>/dev/null | grep -q '\"enabled\":false' && echo 'awake=1' || echo 'awake=0'; " +
      "omarchy-hyprland-toggle-enabled window-no-gaps >/dev/null 2>&1 && echo 'gaps=0' || echo 'gaps=1'; " +
      "omarchy hyprland animations off >/dev/null 2>&1 && echo 'anim=0' || echo 'anim=1'; " +
      "omarchy toggle enabled dnd >/dev/null 2>&1 && echo 'dnd=1' || echo 'dnd=0'; " +
      "omarchy-capture-screenrecording --status >/dev/null 2>&1 && echo 'rec=1' || echo 'rec=0'; " +
      "printf 'ncount=%s\\n' \"$(jq -r 'length' ~/.local/state/omarchy/notifications/history.json 2>/dev/null || echo 0)\""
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
          if (k === "host" && v) root.hostName = v.slice(0, 40)
          else if (k === "uptime" && v) root.uptimeText = ControlModel.formatUptime(parseFloat(v))
          else if (k === "omarchy" && v) root.omarchyVersion = "Omarchy " + v.slice(0, 20)
          else if (k === "hypr" && v) root.hyprlandVersion = "Hyprland " + v.slice(0, 20)
          else if (k === "barBg" && v) root.barBg = v
          else if (k === "dockVis" && v) root.dockVis = v
          else if (k === "night") root.nightOn = (v === "1")
          else if (k === "awake") root.stayAwakeOn = (v === "1")
          else if (k === "gaps") root.gapsOn = (v === "1")
          else if (k === "anim") root.animOn = (v === "1")
          else if (k === "dnd") root.dndOn = (v === "1")
          else if (k === "rec") root.recordingOn = (v === "1")
          else if (k === "ncount") root.notifCount = Math.max(0, parseInt(v, 10) || 0)
        }
      }
    }
  }

  OverlayWindow {
    id: panel
    shown: root.opened
    WlrLayershell.namespace: "tovyosef-control-center"

    Rectangle {
      anchors.fill: parent
      color: Commons.Color.menu.scrim
      opacity: root.opened ? 0.55 : 0
      Behavior on opacity {
        NumberAnimation { duration: Style.duration(root.opened ? 180 : 120); easing.type: Easing.OutCubic }
      }
    }

    MouseArea {
      anchors.fill: parent
      acceptedButtons: Qt.LeftButton | Qt.RightButton
      onClicked: root.close()
    }

    BorderSurface {
      id: card
      width: root.cardWidth
      height: root.cardHeight
      x: {
        if (root.barPos === "left") return root.barThickness + root.barGap
        if (root.barPos === "right") return panel.width - root.barThickness - root.barGap - width
        var desired = root.anchorX >= 0 ? (root.anchorX - width / 2) : (panel.width - width - root.edgeMargin)
        return Math.max(root.edgeMargin, Math.min(panel.width - width - root.edgeMargin, Math.round(desired)))
      }
      y: {
        if (root.barPos === "bottom") return panel.height - root.barThickness - root.barGap - height
        if (root.barPos === "left" || root.barPos === "right") {
          var desiredY = root.anchorY >= 0 ? (root.anchorY - height / 2) : root.edgeMargin
          return Math.max(root.edgeMargin, Math.min(panel.height - height - root.edgeMargin, Math.round(desiredY)))
        }
        return root.barThickness + root.barGap
      }
      radius: Style.cornerRadius
      color: Commons.Color.menu.background
      borderSpec: Border.surfaceSpec("menu", "border", Commons.Color.menu.border, root.borderWidth)
      padding: 0

      opacity: root.opened ? 1 : 0
      scale: root.opened ? 1 : 0.97
      transformOrigin: root.barPos === "bottom" ? Item.Bottom
        : (root.barPos === "left" ? Item.Left
        : (root.barPos === "right" ? Item.Right : Item.Top))
      Behavior on opacity {
        NumberAnimation { duration: Style.duration(root.opened ? 180 : 120); easing.type: Easing.OutCubic }
      }
      Behavior on scale {
        NumberAnimation { duration: Style.duration(root.opened ? 180 : 120); easing.type: Easing.Bezier; easing.bezierCurve: Style.easeOut }
      }

      MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
      }

      Item {
        id: keyCatcher
        anchors.fill: parent
        focus: true
        Keys.priority: Keys.BeforeItem
        Keys.onPressed: function(event) {
          if (event.key === Qt.Key_Escape) {
            root.close()
            event.accepted = true
          } else if (event.key === Qt.Key_Tab) {
            root.cycleTab(1)
            event.accepted = true
          } else if (event.key === Qt.Key_Backtab) {
            root.cycleTab(-1)
            event.accepted = true
          }
        }
      }

      // FIXED COMPACT ICON-ONLY LEFT RAIL (matches Unified Launcher!)
      Item {
        id: leftRail
        anchors.left: parent.left
        anchors.leftMargin: root.borderWidth
        anchors.top: parent.top
        anchors.topMargin: root.borderWidth
        anchors.bottom: parent.bottom
        anchors.bottomMargin: root.borderWidth
        width: root.railWidth

        Rectangle {
          anchors.fill: parent
          color: Util.alpha(Commons.Color.menu.text, 0.03)
        }

        Column {
          anchors.top: parent.top
          anchors.topMargin: Style.space(10)
          anchors.horizontalCenter: parent.horizontalCenter
          spacing: Style.space(4)

          Repeater {
            model: root.tabDefs
            delegate: Item {
              id: rBtn
              required property var modelData
              readonly property bool isActive: root.activeTab === modelData.id

              width: root.railWidth
              height: Style.space(40)

              Rectangle {
                visible: rBtn.isActive
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                width: Style.space(3)
                height: Style.space(22)
                radius: width / 2
                color: Commons.Color.menu.selectedBackground
              }

              Rectangle {
                anchors.centerIn: parent
                width: Style.space(36)
                height: Style.space(36)
                radius: Style.cornerRadius
                color: rBtn.isActive
                  ? Commons.Color.menu.selectedBackground
                  : (rArea.containsMouse ? Util.alpha(Commons.Color.menu.text, 0.12) : "transparent")

                Text {
                  textFormat: Text.PlainText
                  anchors.centerIn: parent
                  text: rBtn.modelData.id === "notifications" && root.dndOn ? "󰂛" : rBtn.modelData.icon
                  color: rBtn.isActive ? Commons.Color.menu.selectedText : Commons.Color.menu.text
                  opacity: rBtn.isActive ? 1 : (rArea.containsMouse ? 0.95 : 0.72)
                  font.family: Style.font.family
                  font.pixelSize: Math.round(Style.font.heading * 1.12)
                }

                Rectangle {
                  visible: rBtn.modelData.id === "notifications" && root.notifCount > 0 && !rBtn.isActive
                  anchors.top: parent.top
                  anchors.right: parent.right
                  anchors.topMargin: Style.space(5)
                  anchors.rightMargin: Style.space(5)
                  width: Style.space(7)
                  height: width
                  radius: width / 2
                  color: Commons.Color.menu.selectedBackground
                }
              }

              MouseArea {
                id: rArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onEntered: {
                  var mapped = rBtn.mapToItem(card, 0, rBtn.height / 2)
                  root.hoveredRailId = rBtn.modelData.id
                  root.hoveredRailY = mapped.y
                }
                onExited: {
                  if (root.hoveredRailId === rBtn.modelData.id) root.hoveredRailId = ""
                }
                onClicked: root.selectTab(rBtn.modelData.id)
              }
            }
          }
        }
      }

      // Vertical divider
      Rectangle {
        id: railDivider
        anchors.left: leftRail.right
        anchors.top: parent.top
        anchors.topMargin: root.borderWidth
        anchors.bottom: parent.bottom
        anchors.bottomMargin: root.borderWidth
        width: Style.space(1)
        color: Util.alpha(Commons.Color.menu.text, 0.12)
      }

      // Main pane
      Column {
        anchors.left: railDivider.right
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.leftMargin: root.contentPadding
        anchors.rightMargin: root.contentPadding + root.borderWidth
        anchors.topMargin: root.contentPadding + root.borderWidth
        anchors.bottomMargin: root.contentPadding + root.borderWidth
        spacing: Style.space(10)

        // Pane Header
        Item {
          width: parent.width
          height: Style.space(30)

          Row {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            spacing: Style.space(8)

            Text {
              textFormat: Text.PlainText
              text: root.currentTabDef.icon
              color: Commons.Color.menu.text
              font.family: Style.font.family
              font.pixelSize: Style.font.subtitle
              anchors.verticalCenter: parent.verticalCenter
            }

            Text {
              textFormat: Text.PlainText
              text: strings.t(root.currentTabDef.labelKey)
              color: Commons.Color.menu.text
              font.family: Style.font.menuFamily
              font.pixelSize: Style.font.heading
              font.bold: true
              anchors.verticalCenter: parent.verticalCenter
            }
          }

          Rectangle {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            width: Style.space(28)
            height: width
            radius: Style.cornerRadius
            color: closeArea.containsMouse ? Util.alpha(Commons.Color.menu.text, 0.14) : "transparent"

            Text {
              textFormat: Text.PlainText
              anchors.centerIn: parent
              text: "󰅖"
              color: Commons.Color.menu.text
              opacity: 0.75
              font.family: Style.font.family
              font.pixelSize: Style.font.body
            }

            MouseArea {
              id: closeArea
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: root.close()
            }
          }
        }

        Rectangle {
          width: parent.width
          height: Style.space(1)
          color: Util.alpha(Commons.Color.menu.text, 0.10)
        }

        // Dynamic tab body (only loads active tab while panel is open!)
        Loader {
          id: tabLoader
          width: parent.width
          height: parent.height - Style.space(52)
          active: root.opened
          source: Qt.resolvedUrl(root.currentTabDef.file)
          onLoaded: {
            if (item && "ctx" in item) item.ctx = root
          }
        }
      }

      // Floating hover label for the icon-only left rail
      BorderSurface {
        visible: root.hoveredRailId.length > 0
        z: 50
        x: root.borderWidth + root.railWidth + Style.space(6)
        y: Math.max(Style.space(8), Math.min(card.height - height - Style.space(8), root.hoveredRailY - height / 2))
        radius: Style.cornerRadius
        color: Commons.Color.menu.background
        borderSpec: Border.surfaceSpec("menu", "border", Commons.Color.menu.border, 1)
        width: tipText.implicitWidth + Style.spacing.md * 2
        height: Style.space(28)

        Text {
          id: tipText
          textFormat: Text.PlainText
          anchors.centerIn: parent
          text: {
            for (var i = 0; i < root.tabDefs.length; i++) {
              if (root.tabDefs[i].id === root.hoveredRailId) return strings.t(root.tabDefs[i].labelKey)
            }
            return ""
          }
          color: Commons.Color.menu.text
          font.family: Style.font.menuFamily
          font.pixelSize: Style.font.body
          font.bold: true
        }
      }
    }
  }
}
