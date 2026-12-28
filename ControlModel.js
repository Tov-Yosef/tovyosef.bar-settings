.pragma library

// Shared formatting & parsing helpers for the Control Center.

function formatUptime(seconds) {
  var s = Math.max(0, Math.floor(Number(seconds) || 0))
  var d = Math.floor(s / 86400)
  var h = Math.floor((s % 86400) / 3600)
  var m = Math.floor((s % 3600) / 60)
  if (d > 0) return d + "d " + h + "h " + m + "m"
  if (h > 0) return h + "h " + m + "m"
  return m + "m"
}

function formatBytes(bytes) {
  var b = Math.max(0, Number(bytes) || 0)
  if (b >= 1073741824) return (b / 1073741824).toFixed(1) + " GB"
  if (b >= 1048576) return (b / 1048576).toFixed(0) + " MB"
  if (b >= 1024) return (b / 1024).toFixed(0) + " KB"
  return Math.round(b) + " B"
}

function formatSpeed(bytesPerSec) {
  var b = Math.max(0, Number(bytesPerSec) || 0)
  if (b >= 1048576) return (b / 1048576).toFixed(1) + " MB/s"
  if (b >= 1024) return (b / 1024).toFixed(0) + " KB/s"
  return Math.round(b) + " B/s"
}

function formatDuration(seconds) {
  var s = Math.max(0, Math.floor(Number(seconds) || 0))
  var m = Math.floor(s / 60)
  var r = s % 60
  return m + ":" + (r < 10 ? "0" + r : String(r))
}

function formatRelativeTime(tsSeconds) {
  var now = Date.now() / 1000
  var diff = Math.max(0, Math.floor(now - (Number(tsSeconds) || now)))
  if (diff < 60) return "just now"
  if (diff < 3600) return Math.floor(diff / 60) + "m ago"
  if (diff < 86400) return Math.floor(diff / 3600) + "h ago"
  return Math.floor(diff / 86400) + "d ago"
}

function weatherGlyphForCode(code) {
  var c = parseInt(code, 10)
  if (isNaN(c)) return "󰖕"
  if (c === 113) return "󰖙"
  if (c === 116) return "󰖕"
  if (c === 119 || c === 122) return "󰖐"
  if (c === 143 || c === 248 || c === 260) return "󰖑"
  if (c === 200 || c === 386 || c === 389 || c === 392 || c === 395) return "󰖓"
  if ((c >= 227 && c <= 230) || (c >= 323 && c <= 338) || (c >= 368 && c <= 377)) return "󰖘"
  return "󰖗"
}

function parseWeatherJson(raw) {
  if (!raw || raw.length > 200000) return null
  var data
  try { data = JSON.parse(raw) } catch (e) { return null }
  var cur = data && Array.isArray(data.current_condition) ? data.current_condition[0] : null
  if (!cur) return null
  var cleanNum = function(v) { return String(v || "").replace(/[^0-9.\-]/g, "").slice(0, 8) }
  var cleanStr = function(v, maxLen) { return String(v || "").slice(0, maxLen || 36) }
  var area = data.nearest_area && data.nearest_area[0] && data.nearest_area[0].areaName && data.nearest_area[0].areaName[0]
    ? cleanStr(data.nearest_area[0].areaName[0].value, 36) : ""
  var region = data.nearest_area && data.nearest_area[0] && data.nearest_area[0].region && data.nearest_area[0].region[0]
    ? cleanStr(data.nearest_area[0].region[0].value, 32) : ""
  var desc = cur.weatherDesc && cur.weatherDesc[0] ? cleanStr(cur.weatherDesc[0].value, 40) : ""
  var days = []
  if (Array.isArray(data.weather)) {
    for (var i = 0; i < data.weather.length && i < 3; i++) {
      var d = data.weather[i]
      if (!d) continue
      var mid = Array.isArray(d.hourly) && d.hourly.length > 4 ? d.hourly[4] : (Array.isArray(d.hourly) ? d.hourly[0] : null)
      days.push({
        date: cleanStr(d.date, 16),
        minF: cleanNum(d.mintempF),
        maxF: cleanNum(d.maxtempF),
        code: mid ? cleanStr(mid.weatherCode, 6) : "",
        glyph: weatherGlyphForCode(mid ? mid.weatherCode : ""),
        desc: mid && mid.weatherDesc && mid.weatherDesc[0] ? cleanStr(mid.weatherDesc[0].value, 30) : ""
      })
    }
  }
  return {
    tempF: cleanNum(cur.temp_F),
    feelsF: cleanNum(cur.FeelsLikeF),
    humidity: cleanNum(cur.humidity),
    windMph: cleanNum(cur.windspeedMiles),
    windDir: cleanStr(cur.winddir16Point, 6),
    uv: cleanNum(cur.uvIndex),
    desc: desc,
    code: cleanStr(cur.weatherCode, 6),
    glyph: weatherGlyphForCode(cur.weatherCode),
    location: area,
    region: region,
    forecast: days
  }
}

// 42-cell (6x7) calendar month grid (Sunday start).
function buildCalendarCells(year, monthIndex) {
  var first = new Date(year, monthIndex, 1)
  var startDay = first.getDay()
  var daysInMonth = new Date(year, monthIndex + 1, 0).getDate()
  var prevMonthDays = new Date(year, monthIndex, 0).getDate()
  var now = new Date()
  var cells = []
  for (var i = 0; i < 42; i++) {
    var dayNum
    var inMonth = true
    var cellYear = year
    var cellMonth = monthIndex
    if (i < startDay) {
      dayNum = prevMonthDays - startDay + i + 1
      inMonth = false
      cellMonth = monthIndex - 1
    } else if (i >= startDay + daysInMonth) {
      dayNum = i - (startDay + daysInMonth) + 1
      inMonth = false
      cellMonth = monthIndex + 1
    } else {
      dayNum = i - startDay + 1
    }
    var dt = new Date(cellYear, cellMonth, dayNum)
    var isToday = dt.getFullYear() === now.getFullYear() &&
                  dt.getMonth() === now.getMonth() &&
                  dt.getDate() === now.getDate()
    cells.push({
      day: dayNum,
      inMonth: inMonth,
      isToday: isToday
    })
  }
  return cells
}
