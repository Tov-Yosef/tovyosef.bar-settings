.pragma library

// Pure layout, snapping, and display-mode helpers for MonitorTab.qml.

function logicalRect(display) {
  var scale = Number(display.scale) || 1
  var w = Math.round((Number(display.width) || 1920) / scale)
  var h = Math.round((Number(display.height) || 1080) / scale)
  if ((Number(display.transform) || 0) % 2 === 1) {
    var tmp = w
    w = h
    h = tmp
  }
  return {
    name: String(display.name || ""),
    x: Number(display.x) || 0,
    y: Number(display.y) || 0,
    w: w,
    h: h
  }
}

function copyRects(rects) {
  var out = []
  for (var i = 0; rects && i < rects.length; i++) {
    out.push({
      name: rects[i].name,
      x: rects[i].x,
      y: rects[i].y,
      w: rects[i].w,
      h: rects[i].h
    })
  }
  return out
}

function overlaps(a, b) {
  return a.x < b.x + b.w && b.x < a.x + a.w && a.y < b.y + b.h && b.y < a.y + a.h
}

function layoutBounds(rects) {
  var minX = Infinity, minY = Infinity, maxR = -Infinity, maxB = -Infinity
  for (var i = 0; i < rects.length; i++) {
    minX = Math.min(minX, rects[i].x)
    minY = Math.min(minY, rects[i].y)
    maxR = Math.max(maxR, rects[i].x + rects[i].w)
    maxB = Math.max(maxB, rects[i].y + rects[i].h)
  }
  if (!isFinite(minX)) return { x: 0, y: 0, w: 1, h: 1 }
  return { x: minX, y: minY, right: maxR, bottom: maxB, w: Math.max(1, maxR - minX), h: Math.max(1, maxB - minY) }
}

function normalizeLayout(rects) {
  var b = layoutBounds(rects)
  return rects.map(function(r) {
    return { name: r.name, x: Math.round(r.x - b.x), y: Math.round(r.y - b.y), w: r.w, h: r.h }
  })
}

function alignAlong(pos, size, start, length, snap) {
  var aligned = Math.round(Math.max(start - size + 1, Math.min(start + length - 1, pos)))
  var targets = [start, start + (length - size) / 2, start + length - size]
  var best = aligned
  var bestDist = snap
  for (var i = 0; i < targets.length; i++) {
    var d = Math.abs(aligned - targets[i])
    if (d <= bestDist) {
      best = Math.round(targets[i])
      bestDist = d
    }
  }
  return best
}

function dropDisplay(rects, name, x, y, snap) {
  var all = copyRects(rects)
  var moving = null
  var others = []
  for (var i = 0; i < all.length; i++) {
    if (all[i].name === name) moving = all[i]
    else others.push(all[i])
  }
  if (!moving || others.length === 0) return null

  var best = null
  var bestDist = Infinity
  for (var j = 0; j < others.length; j++) {
    var other = others[j]
    var alongY = alignAlong(y, moving.h, other.y, other.h, snap)
    var alongX = alignAlong(x, moving.w, other.x, other.w, snap)
    var candidates = [
      { x: other.x - moving.w, y: alongY },
      { x: other.x + other.w, y: alongY },
      { x: alongX, y: other.y - moving.h },
      { x: alongX, y: other.y + other.h }
    ]
    for (var c = 0; c < candidates.length; c++) {
      var placed = { name: name, x: candidates[c].x, y: candidates[c].y, w: moving.w, h: moving.h }
      var collides = false
      for (var o = 0; o < others.length; o++) {
        if (overlaps(placed, others[o])) { collides = true; break }
      }
      if (collides) continue
      var dist = Math.hypot(placed.x - x, placed.y - y)
      if (dist < bestDist) {
        best = placed
        bestDist = dist
      }
    }
  }
  if (!best) return null
  return normalizeLayout(all.map(function(r) { return r.name === name ? best : r }))
}

function sameLayout(a, b) {
  if (!a || !b || a.length !== b.length) return false
  for (var i = 0; i < a.length; i++) {
    var match = null
    for (var j = 0; j < b.length; j++) {
      if (b[j].name === a[i].name) { match = b[j]; break }
    }
    if (!match || match.x !== a[i].x || match.y !== a[i].y) return false
  }
  return true
}

function resolutionOptions(availableModes, width, height) {
  if (!Array.isArray(availableModes)) return []
  var sizes = {}
  for (var i = 0; i < availableModes.length; i++) {
    var m = /^(\d+)x(\d+)@/.exec(String(availableModes[i]))
    if (!m) continue
    var w = Number(m[1]), h = Number(m[2])
    if (w > 0 && h > 0) sizes[w + "x" + h] = { w: w, h: h }
  }
  var all = Object.keys(sizes).map(function(k) { return sizes[k] })
  if (all.length === 0) return []
  all.sort(function(a, b) { return b.w * b.h - a.w * a.h || b.w - a.w })
  var aspect = all[0].w / all[0].h
  var opts = all.filter(function(s) {
    return s.h >= 720 && Math.abs(s.w / s.h - aspect) < 0.05
  }).slice(0, 4).map(function(s) { return s.w + "x" + s.h })
  var cur = Number(width) + "x" + Number(height)
  if (sizes[cur] && opts.indexOf(cur) < 0) {
    opts.push(cur)
    opts.sort(function(a, b) { return sizes[b].w * sizes[b].h - sizes[a].w * sizes[a].h })
  }
  return opts.reverse()
}

function resolutionLabel(res) {
  var m = /^(\d+)x(\d+)$/.exec(String(res))
  if (!m) return String(res)
  var w = Number(m[1]), h = Number(m[2])
  if (w >= 3840 && h >= 2160) return "4K"
  return h + "p"
}
