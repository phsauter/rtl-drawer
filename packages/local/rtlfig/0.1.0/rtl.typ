// RTL schematic symbols on CeTZ, on the grid and with the sizes of circuit_symbols.svg.
// One canvas unit is one 8 px major grid step of the template. Symbols are drawn facing east around
// their centre; put() places a port or box anchor on a point, facing any direction. The first of
// several ports is always the top or left one. Ports become anchors "id.port".
#import "@preview/cetz:0.3.4": canvas, draw, coordinate, util

// Lays new over base; only the domains can have values that base does not have
#let overlay(base, new, open: false) = {
  for (k, v) in new {
    assert(open or k in base, message: "theme.toml has an unknown value " + k)
    base.insert(k, if type(v) == dictionary { overlay(base.at(k), v, open: k == "domain") }
      else { v })
  }
  base
}

// rtlfig passes the contents of the theme.toml next to the figure, or of --theme
#let theme = overlay(toml("theme.toml"),
  if "theme" in sys.inputs { toml(bytes(sys.inputs.theme)) } else { (:) })
#let (title-size, small-size, heading-size) = ("title", "small", "heading").map(
  k => theme.text.at(k) * 1pt)

// Colours are a domain name, a colour, or none for the neutral one
#let ink(c) = {
  if c == none { rgb(theme.color.ink) } else if type(c) == str {
    assert(c in theme.domain, message: "unknown domain " + c + "; theme.toml [domain] has "
      + theme.domain.keys().join(", "))
    rgb(theme.domain.at(c))
  } else { c }
}
#let paper = rgb(theme.color.symbol)
#let (dark, light) = (rgb(theme.color.dark), rgb(theme.color.light))
// Mixed in RGB because Inkscape draws oklab() black, and opaque so nothing shows through
#let shade(c, share) = {
  if c == none { paper }
  else { color.mix((ink(c), share * 1%), (paper, (100 - share) * 1%), space: rgb) }
}
#let tint(c) = shade(c, theme.color.tint)
#let accent(c) = shade(c, theme.color.accent)

// Strokes of a line width in theme.toml
#let pen(width, color: none, ..args) = (thickness: theme.line.at(width) * 1pt, paint: ink(color),
  ..args.named())

////////////////
// SVG groups //
////////////////

// Typst keeps the labels of boxes in the SVG, where svg.py finds them, but does not escape & and <
#let tag(kind, value) = label(kind + ":" + json.encode(value, pretty: false)
  .replace("&", "\\u0026").replace("<", "\\u003c"))

// Markers don't count for the size of the drawing
#let marker(kind, value) = draw.floating(draw.content((0, 0), [#box()#tag(kind, value)]))

// Named group in the SVG. Symbols, wires and annotations are already groups.
#let grouped(name, body, kind: "group") = {
  marker(kind, name)
  body
  marker("end", none)
}

// Named part of the figure; the outermost sections are Inkscape layers
#let section = grouped.with(kind: "section")

////////////////
// Lint state //
////////////////

#let record(kind, item) = draw.set-ctx(ctx => {
  let r = ctx.at("rtl", default: (box: (), wire: (), note: (), dot: (), frame: (), text: (),
    arrow: (), flag: ()))
  r.at(kind).push(item)
  ctx.insert("rtl", r)
  ctx
})

#let resolve(ctx, pt) = coordinate.resolve(ctx, pt).at(1).slice(0, 2)

// One line of text; a leading ~ draws a line above it. All text has to go through here:
// Typst writes
// SVG text as outlines, so with --input svg=1 it becomes an empty box that svg.py replaces.
// Text edited in the SVG grows away from `side`, or stays centred.
#let txt(body, size: small-size, weight: "regular", color: none, side: "center") = {
  let over = body.starts-with("~")
  let body = body.trim("~", at: start, repeat: false)
  let t = text(size, font: theme.text.font, weight: weight, fill: ink(color),
    top-edge: "cap-height", bottom-edge: "baseline", body)
  let (align, k) = if "west" in side { ("start", 0) } else if "east" in side { ("end", 1) }
    else { ("middle", 0.5) }
  context box({
    let (width, height) = measure(t)
    // Drawn, because Inkscape puts its own overline on the letters
    if over { place(top, dy: -0.8pt, line(length: width, stroke: 0.4pt + ink(color))) }
    if "svg" in sys.inputs {
      [#box(width: width, height: height)#tag("text", (text: body, font: theme.text.font,
        size: size / 1pt, weight: weight, fill: ink(color).to-hex(), align: align,
        dx: k * width / 1pt, dy: height / 1pt))]
    } else { t }
  })
}

// Text with its measured box recorded for the lint
#let note(pt, body, anchor: "center", pad: 0.8, size: small-size, weight: "regular",
          color: none) = {
  draw.get-ctx(ctx => {
    let (x, y) = resolve(ctx, pt)
    let t = txt(body, size: size, weight: weight, color: color, side: anchor)
    let (w, h) = util.measure(ctx, t)
    let x0 = if "west" in anchor { x + pad } else if "east" in anchor { x - pad - w }
      else { x - w / 2 }
    let y0 = if "south" in anchor { y + pad } else if "north" in anchor { y - pad - h }
      else { y - h / 2 }
    draw.content((x0 + w / 2, y0 + h / 2), t)
    record("note", (x0: x0, y0: y0, x1: x0 + w, y1: y0 + h, id: repr(body)))
  })
}

///////////////
// Placement //
///////////////

#let rot(dir, p) = {
  let (u, v) = p
  if dir == "east" { (u, v) } else if dir == "west" { (-u, v) }
  else if dir == "north" { (-v, u) } else { (-v, -u) }
}

#let normal = (east: (1, 0), west: (-1, 0), north: (0, 1), south: (0, -1))

#let side-of(dir, side) = {
  let (x, y) = rot(dir, normal.at(side))
  if x > 0 { "east" } else if x < 0 { "west" } else if y > 0 { "north" } else { "south" }
}

// Title above a small subtitle, which is a string or a list of lines
#let titled(title, sub) = align(center, stack(spacing: 3.6pt,
  ..if title != none { (txt(title, size: title-size, weight: "bold"),) },
  ..if sub != none { (sub,).flatten().map(s => if s == "" { [] } else { txt(s) }) }))

// Places symbol s with its port or box anchor `anchor` on `at`; name is printed outside on side
// name-at
#let put(id, s, at: (0, 0), anchor: "center", dir: "east", name: none, name-at: "south") = {
  assert(not s.upright or dir in ("east", "west"), message: id + " only faces east or west")
  grouped(id, draw.get-ctx(ctx => {
    let a = resolve(ctx, at)
    let (hw, hh) = if dir in ("east", "west") { (s.w / 2, s.h / 2) } else { (s.h / 2, s.w / 2) }
    let off = if anchor in s.ports { rot(dir, s.ports.at(anchor).slice(0, 2)) } else {
      (if "west" in anchor { -hw } else if "east" in anchor { hw } else { 0 },
       if "north" in anchor { hh } else if "south" in anchor { -hh } else { 0 })
    }
    let (ox, oy) = (a.at(0) - off.at(0), a.at(1) - off.at(1))
    let P(p) = { let (x, y) = rot(dir, p); (ox + x, oy + y) }
    draw.group(name: id, {
      (s.body)(P)
      for (n, p) in s.ports {
        let (x, y, side, label) = p
        draw.anchor(n, P((x, y)))
        if label != none {
          draw.content(P((x, y)), anchor: side-of(dir, side), padding: 0.5,
            txt(label, side: side-of(dir, side)))
        }
      }
      if s.text != none { draw.content(P(s.text.at), s.text.body) }
    })
    if s.text != none {
      let (tw, th) = util.measure(ctx, s.text.body)
      if dir in ("north", "south") { (tw, th) = (th, tw) }
      if tw > s.text.w or th > s.text.h {
        record("text", id + ": text " + repr((tw, th)) + " exceeds " + repr((s.text.w, s.text.h)))
      }
    }
    if s.at("untitled", default: false) { record("text", id + ": block without a title") }
    let g = s.grow
    record("box", (x0: ox - hw - g, y0: oy - hh - g, x1: ox + hw + g, y1: oy + hh + g, id: id))
    if name != none {
      let (nx, ny) = normal.at(name-at)
      let opposite = (north: "south", south: "north", east: "west", west: "east").at(name-at)
      note((ox + nx * hw, oy + ny * hh), name, anchor: opposite, pad: 1)
    }
  }))
}

// A symbol: size, ports (x, y, side, label), drawing, and a centred text with the room it has.
// Upright ones have text in their control head and only face east or west; grow is how far the
// drawing reaches past the box.
#let make(w, h, ports, body, title: none, sub: none, at: (0, 0), room: none, upright: false,
           grow: 0) = (
  w: w, h: h, ports: ports, body: body, upright: upright, grow: grow,
  text: if title == none and sub == none { none } else {
    let (tw, th) = if room == none { (w - 1, h - 1) } else { room }
    (body: titled(title, sub), at: at, w: tw, h: th)
  },
)

// Ports given as (name, side, pos[, label]); pos runs from the top or left end of the side.
// edge(x) is the height of the top edge at x for slanted shapes.
#let on-box(w, h, ports, edge: none) = {
  let top = if edge == none { x => h / 2 } else { edge }
  let pd = (:)
  for p in ports {
    assert(type(p) == array, message: "ports must be a list of (name, side, pos); a single "
      + "port needs a trailing comma: ((name, side, pos),)")
    let (n, side, pos) = p.slice(0, 3)
    let xy = if side == "west" { (-w / 2, h / 2 - pos) }
      else if side == "east" { (w / 2, h / 2 - pos) }
      else if side == "north" { (-w / 2 + pos, top(-w / 2 + pos)) }
      else { (-w / 2 + pos, -top(-w / 2 + pos)) }
    pd.insert(n, (..xy, side, p.at(3, default: none)))
  }
  pd
}

///////////////////
// Drawing parts //
///////////////////

#let poly(P, pts, fill: paper) = {
  assert(type(fill) == type(paper), message: "symbols need an opaque fill")
  draw.line(..pts.map(P), close: true, fill: fill, stroke: pen("symbol", join: "miter"))
}

#let thin(P, ..pts, dash: none, arrow: false) = draw.line(..pts.pos().map(P),
  stroke: pen("detail", dash: dash),
  mark: if arrow {
    (end: ">", fill: ink(none), length: 0.9, width: 0.9, stroke: pen("detail") + (thickness: 0pt))
  })

#let bubble(P, p) = draw.circle(P(p), radius: 0.5, fill: paper, stroke: pen("symbol"))

// Clock notch on the given side, its base centred on p
#let notch(P, p, side, fill: paper) = {
  let (x, y) = p
  let (nx, ny) = normal.at(side)
  poly(P, ((x - 0.875 * ny, y - 0.875 * nx), (x - 1.75 * nx, y - 1.75 * ny),
    (x + 0.875 * ny, y + 0.875 * nx)), fill: fill)
}

// Control head of height h on a neck, standing on y, in the colour of its domain
#let head(P, x, y, w, h, dom: none) = poly(P, (
  (x - w / 2 + 0.5, y), (x - w / 2 + 0.5, y + 1), (x - w / 2, y + 1), (x - w / 2, y + 1 + h),
  (x + w / 2, y + 1 + h), (x + w / 2, y + 1), (x + w / 2 - 0.5, y + 1),
  (x + w / 2 - 0.5, y)), fill: accent(dom))

#let rectangle(x0, y0, x1, y1) = ((x0, y0), (x0, y1), (x1, y1), (x1, y0))

//////////////
// Patterns //
//////////////

// A pattern shows what is inside a symbol. It draws (P, w, h) into a w × h area around (0, 0), so
// block(), fsm() and headed() take any of them.

#let cell(P, x0, y0, x1, y1, fill: paper, dash: none) = draw.rect(P((x0, y0)), P((x1, y1)),
  fill: fill, stroke: pen("detail", dash: dash))

// Splits the width w between names by their length, as (name, left, right)
#let columns(w, names) = {
  let k = w / names.map(n => n.len() + 1).sum()
  let x = -w / 2
  for n in names {
    let next = x + k * (n.len() + 1)
    ((n, x, next),)
    x = next
  }
}

// Queue entries
#let slots(n: 6) = (P, w, h) => for i in range(n) {
  let x = 2 * i - n + 1
  draw.line(P((x, -calc.min(h, 4.2) / 2)), P((x, calc.min(h, 4.2) / 2)), stroke: pen("symbol"))
}

// Parallel queues, one for each name
#let queues(..names, depth: 8) = (P, w, h) => {
  let names = names.pos()
  let pitch = h / names.len()
  assert(pitch >= 2, message: "each queue needs 2 units of height")
  let x = calc.max(..names.map(n => n.len())) + 1 - w / 2
  let step = (w / 2 - x) / depth
  for (i, n) in names.enumerate() {
    let y = h / 2 - pitch * (i + 0.5)
    draw.content(P(((x - 1 - w / 2) / 2, y)), txt(n))
    for c in range(depth) { cell(P, x + c * step, y - 0.7, x + (c + 1) * step, y + 0.7) }
  }
}

// Circular buffer with its pointers in order; the entries between the outer ones are in use
#let ring(..pointers, depth: 10) = (P, w, h) => {
  let pointers = pointers.pos()
  let at(i) = w * ((i + 0.5) / pointers.len() - 0.5)
  let step = w / depth
  for c in range(depth) {
    let x = (c + 0.5) * step - w / 2
    let used = at(0) < x and x < at(pointers.len() - 1)
    cell(P, x - step / 2, 0.6, x + step / 2, 2.8, fill: if used { light } else { paper })
  }
  for (i, n) in pointers.enumerate() {
    thin(P, (at(i), -1.2), (at(i), 0.5), arrow: true)
    draw.content(P((at(i), -2.4)), txt(n))
  }
}

// Table with named columns, such as a register file, scoreboard or tag store
#let entries(..names, rows: 3) = (P, w, h) => {
  let step = h / (rows + 1)
  assert(step >= 2, message: "each row needs 2 units of height")
  for (n, x0, x1) in columns(w, names.pos()) {
    for i in range(rows) { cell(P, x0, i * step - h / 2, x1, (i + 1) * step - h / 2) }
    cell(P, x0, h / 2 - step, x1, h / 2, fill: light)
    draw.content(P(((x0 + x1) / 2, (h - step) / 2)), txt(n))
  }
}

// Shift register
#let chain(n: 4) = (P, w, h) => {
  thin(P, (-w / 2, 0), (w / 2, 0), arrow: true)
  let step = (w - 2) / n
  for i in range(n) {
    let x = 1 + step * (i + 0.5) - w / 2 - 0.4
    cell(P, x - 1.25, -1.5, x + 1.25, 1.5)
  }
}

// Format of a word or packet; the given fields are added (shaded) or removed (dashed)
#let fields(..names, added: (), removed: ()) = (P, w, h) => {
  for (i, (n, x0, x1)) in columns(w, names.pos()).enumerate() {
    cell(P, x0, -1.3, x1, 1.3, fill: if i in added { light } else { paper },
      dash: if i in removed { (1.2pt, 1pt) })
    draw.content(P(((x0 + x1) / 2, 0)), txt(n))
  }
}

// Packet with shaded ends, such as a header and a checksum; check adds a check mark
#let frame(check: false) = (P, w, h) => {
  let (x0, n) = if check { (-5.4, 6) } else { (-4.8, 8) }
  for i in range(n) {
    let x = x0 + 1.2 * i
    cell(P, x, -1.2, x + 1.2, 1.2, fill: if i in (0, n - 1) { dark } else { paper })
  }
  if check { draw.line(P((2.8, 0)), P((3.8, -1.3)), P((5.6, 1.7)), stroke: pen("symbol")) }
}

// Count up to a limit, or up and down
#let steps(limit: false) = (P, w, h) => {
  let levels = if limit { (0, 1, 2, 3, 4) } else { (0, 1, 2, 1, 0) }
  let (dx, dy) = (w / 6, (h - 1.6) / calc.max(..levels))
  let y0 = 0.4 - h / 2
  thin(P, ..levels.enumerate().map(((i, n)) =>
    (((i - 2.5) * dx, y0 + n * dy), ((i - 1.5) * dx, y0 + n * dy))).join())
  if limit {
    thin(P, (-w / 2, h / 2 - 0.4), (w / 2, h / 2 - 0.4), dash: (1.2pt, 1pt))
  }
}

// Bit pattern that is matched or generated
#let bits(value) = (P, w, h) => draw.content(P((0, 0)), txt(value, size: title-size))

// Window on a stream, such as in detectors and parsers
#let window(n: 9, first: 3, last: 6) = (P, w, h) => {
  let step = calc.min(w / n, 1.2)
  let x(i) = (i - n / 2) * step
  for i in range(n) {
    cell(P, x(i), -1.2, x(i + 1), 0.8, fill: if first <= i and i <= last { dark } else { paper })
  }
  thin(P, (x(first), 1.2), (x(first), 2), (x(last + 1), 2), (x(last + 1), 1.2))
}

// Dropped part of a stream
#let drop = (P, w, h) => {
  for x in (-4.8, -3.6, -2.4, -1.2) { cell(P, x, -1.2, x + 1.2, 1.2, fill: dark) }
  for s in (-1, 1) { thin(P, (1.6, -1.2 * s), (4, 1.2 * s)) }
}

#let clock-wave = (P, w, h) => thin(P, (-5, -1.5), (-4, -1.5), (-4, 1.5), (-2, 1.5), (-2, -1.5),
  (0, -1.5), (0, 1.5), (2, 1.5), (2, -1.5), (4, -1.5), (4, 1.5), (5, 1.5))

// Digits that count, with a +1 (or -1) on the way back from the output to the input
#let counter(up: true) = (P, w, h) => {
  for (i, d) in ("0", "0", "1").enumerate() {
    let x = -5.5 + 2.6 * i
    cell(P, x, -2, x + 2.6, 0)
    draw.content(P((x + 1.3, -1)), txt(d))
  }
  thin(P, (2.3, -1), (3.4, -1), (3.4, 1.3), (-4.2, 1.3), (-4.2, 0.2), arrow: true)
  draw.content(P((4.9, 0.1)), txt(if up { "+1" } else { "−1" }))
}

// Crossbar: every input wired to every output
#let xbar(n: 3) = (P, w, h) => {
  let pos(i) = 1.6 * (i - (n - 1) / 2)
  for i in range(n) { for j in range(n) { thin(P, (-3, pos(i)), (3, pos(j))) } }
  for i in range(n) {
    for x in (-3, 3) {
      draw.circle(P((x, pos(i))), radius: 0.35, fill: ink(none), stroke: none)
    }
  }
}

// Demultiplexer, one input to n outputs; merge: true turns it into a multiplexer
#let fan(n: 3, merge: false) = (P, w, h) => {
  let s = if merge { -1 } else { 1 }
  let pos(i) = if n == 1 { 0 } else { 3.2 * (i / (n - 1) - 0.5) }
  draw.line(..((-1.2 * s, -1.1), (-1.2 * s, 1.1), (1.2 * s, 2), (1.2 * s, -2)).map(P),
    close: true, fill: paper, stroke: pen("detail"))
  thin(P, (-4 * s, 0), (-1.2 * s, 0))
  for i in range(n) { thin(P, (1.2 * s, pos(i)), (4 * s, pos(i))) }
}

// Pipeline cut: a register shown as one bar across the path
#let cut = (P, w, h) => {
  thin(P, (-4, 0), (4, 0))
  draw.rect(P((-0.6, -2.4)), P((0.6, 2.4)), fill: ink(none), stroke: none)
}

// Addressed storage: a stack of words, each behind its address (at most 3 drawn)
#let words(n: 3) = (P, w, h) => {
  let n = calc.min(n, 3)
  let k = (4 + 0.6) / n
  for r in range(n) {
    let y = 2 - k * r
    cell(P, -3.6, y - k + 0.6, -2.2, y, fill: light)
    cell(P, -2.2, y - k + 0.6, 3.6, y)
  }
}

// Addressed storage behind its decoder, as array draws it; fixed: true shows fixed bits as rom
#let storage(fixed: false) = (P, w, h) => {
  cell(P, -2.6, -2, 2.6, 2)
  for (c, x) in (-1.5, -0.5, 0.5, 1.5).enumerate() {
    thin(P, (x / 4, 1.8), (x, 1.1), dash: (0.6pt, 0.6pt))
    if fixed {
      for r in range(3) {
        let y = 0.55 - 0.85 * r
        cell(P, x - 0.28, y - 0.28, x + 0.28, y + 0.28, fill: if calc.rem(r + c, 2) == 0 { paper }
          else { ink(none) })
      }
    } else { draw.line(P((x, -1.6)), P((x, 0.9)), stroke: pen("detail")) }
  }
}

// USB trident
#let usb = (P, w, h) => {
  thin(P, (-5, 0), (4.5, 0), arrow: true)
  thin(P, (-2.5, 0), (-1, 1.6), (1.5, 1.6))
  cell(P, 1.5, 1, 2.7, 2.2)
  thin(P, (-0.5, 0), (1, -1.6), (2.5, -1.6))
  cell(P, 2.5, -2.1, 3.5, -1.1, fill: dark)
}

// Connector shell with its pins, rows of the given counts (VGA: 5, 5, 5)
#let connector(..rows) = (P, w, h) => {
  let rows = if rows.pos() == () { (5, 5, 5) } else { rows.pos() }
  let wide = calc.max(..rows)
  let (x, y) = (0.7 * wide + 0.6, 0.6 * rows.len() + 0.3)
  draw.line(..((-x, y), (x, y), (x - 0.8, -y), (-x + 0.8, -y)).map(P), close: true,
    fill: paper, stroke: pen("detail"))
  for (r, k) in rows.enumerate() {
    for c in range(k) {
      draw.circle(P((1.4 * (c - (k - 1) / 2) + 0.35 * (r - 1), 1.2 * ((rows.len() - 1) / 2 - r))),
        radius: 0.3, fill: ink(none), stroke: none)
    }
  }
}

// Requests merging into one grant, picked in turn (round robin)
#let arbiter(n: 3) = (P, w, h) => {
  for i in range(n) {
    let y = 1.4 * ((n - 1) / 2 - i)
    thin(P, (-5.5, y), (-3, y), (-1.2, 0.3 * y))
  }
  draw.circle(P((0.3, 0)), radius: 1.5, fill: paper, stroke: pen("detail"))
  draw.arc(P((0.3, 0)), start: 40deg, stop: 320deg, radius: 0.8, anchor: "origin",
    stroke: pen("detail"),
    mark: (end: ">", fill: ink(none), length: 0.7, width: 0.7,
      stroke: pen("detail") + (thickness: 0pt)))
  thin(P, (1.8, 0), (5.5, 0), arrow: true)
}

// Transfer cut at boundaries into unequal pieces
#let split = (P, w, h) => {
  let x = -5.6
  for len in (3.4, 2, 4) {
    cell(P, x, -0.9, x + len, 0.9, fill: light)
    x += len + 1
    if len != 4 { thin(P, (x - 0.5, -1.9), (x - 0.5, 1.9), dash: (1.2pt, 1pt)) }
  }
}

// Bytes moved sideways from one row to the shifted next row
#let realign = (P, w, h) => {
  for (y, dx) in ((0.8, 0), (-2, 1.5)) {
    for i in range(4) { cell(P, -5 + dx + 2.1 * i, y, -3 + dx + 2.1 * i, y + 1.2) }
  }
  for i in range(4) {
    let x = -4 + 2.1 * i
    thin(P, (x, 0.7), (x + 1.5, -0.7), arrow: true)
  }
}

// Wide transfer in, narrow protocol out
#let bridge = (P, w, h) => {
  draw.line(..((-5.5, -0.8), (-2.8, -0.8), (-2.8, -1.4), (-1.2, 0), (-2.8, 1.4), (-2.8, 0.8),
    (-5.5, 0.8)).map(P), close: true, fill: dark, stroke: pen("detail"))
  cell(P, -1.2, -1.8, 1.2, 1.8)
  for y in (-1.2, 0, 1.2) { thin(P, (1.2, y), (5.5, y), arrow: true) }
}

// Phase detector, oscillator and feedback
#let pll-loop = (P, w, h) => {
  draw.circle(P((-3.6, 0.4)), radius: 1.1, fill: paper, stroke: pen("detail"))
  for k in (-0.5, 0.5) { thin(P, (-4.1, 0.4 - k), (-3.1, 0.4 + k)) }
  thin(P, (-2.5, 0.4), (0.3, 0.4), arrow: true)
  draw.circle(P((1.9, 0.4)), radius: 1.6, fill: paper, stroke: pen("detail"))
  for s in (-1, 1) {
    draw.bezier(P((1.9 + s, 0.4)), P((1.9, 0.4)), P((1.9 + 0.7 * s, 0.4 - 1.2 * s)),
      P((1.9 + 0.3 * s, 0.4 - 1.2 * s)), stroke: pen("detail"))
  }
  thin(P, (3.5, 0.4), (5.4, 0.4))
  thin(P, (4.6, 0.4), (4.6, -2.2), (-3.6, -2.2), (-3.6, -0.7), arrow: true)
}

////////////
// Blocks //
////////////

// Standard block size for the abstract levels
#let std = (16, 14)

// Draws a pattern around p into a w × h area
#let fill-area(P, p, pattern, w, h) = pattern(((x, y)) => P((p.at(0) + x, p.at(1) + y)), w, h)

// Where the title goes when a pattern is above it
// With a pattern, the title and the pattern below it are centred together as one unit
#let text-height(sub) = 3.4 + 2.3 * if sub == none { 0 } else if type(sub) == str { 1 } else {
  sub.len() }
// Large blocks scale their pattern up, to at most twice its size
#let stack-of(w, h, sub) = {
  let t = text-height(sub)
  let k = calc.max(1, calc.min(2, (h - t - 1.5) / 4, (w - 2) / 12))
  let ih = calc.min(4 * k, h - t - 1.5)
  let g = t + 0.6 + ih
  (t: t, ih: ih, k: k, title: g / 2 - t / 2, icon: -g / 2 + ih / 2)
}
#let below(w, h, pattern, sub) = if pattern != none {
  let st = stack-of(w, h, sub)
  (at: (0, st.title), room: (w - 1, st.t))
}
#let icon(P, w, h, pattern, sub, pad) = {
  let st = stack-of(w, h, sub)
  pattern(((x, y)) => P((st.k * x, st.icon + st.k * y)), (w - pad) / st.k, st.ih / st.k)
}

// Fill of a block of a [kind]: its light shade, diluted to stay subtle
#let kind-fill(kind) = {
  assert(kind == none or kind in theme.kind, message: "unknown kind " + repr(kind)
    + "; theme.toml [kind] has " + theme.kind.keys().join(", "))
  if kind == none { paper } else {
    color.mix((rgb(theme.kind.at(kind).first()), theme.color.kind * 1%),
      (paper, (100 - theme.color.kind) * 1%), space: rgb)
  }
}

// Box with an optional pattern above its title; clocks names the ports with a clock notch, for
// blocks that work on a clock. Otherwise the region shows the clock.
// Optional blocks (present by a configuration parameter) have a dashed outline; kind fills
// the block by its function (theme [kind])
#let block(..size, title: none, sub: none, pattern: none, ports: (), clocks: (),
           optional: false, kind: none) = {
  let (w, h) = if size.pos().len() == 2 { size.pos() } else { std }
  let pd = on-box(w, h, ports)
  let fill = kind-fill(kind)
  make(w, h, pd, P => {
    draw.rect(P((-w / 2, -h / 2)), P((w / 2, h / 2)), fill: fill, radius: 0.8,
      stroke: pen("symbol", dash: if optional { (2pt, 1.5pt) }))
    if pattern != none { icon(P, w, h, pattern, sub, 2.5) }
    for c in clocks { notch(P, pd.at(c).slice(0, 2), pd.at(c).at(2)) }
  }, title: title, sub: sub, ..below(w, h, pattern, sub)) + (untitled: title in (none, ""))
}

// State machine: circled corners in the colour of its domain
#let fsm(w, h, title: none, sub: none, pattern: none, ports: (), dom: none, kind: none) = make(
  w, h, on-box(w, h, ports), P => {
    poly(P, rectangle(-w / 2, -h / 2, w / 2, h / 2), fill: kind-fill(kind))
    for (x, y) in rectangle(-w / 2, -h / 2, w / 2, h / 2) {
      draw.circle(P((x, y)), radius: 1, fill: accent(dom), stroke: pen("symbol"))
    }
    if pattern != none { icon(P, w, h, pattern, sub, 4) }
  }, title: title, sub: sub, grow: 1, ..below(w, h, pattern, sub))

// State with its title in a control head, such as a buffer, table or counter; the pattern in the
// body shows which. The data ports "in" and "out" are at the middle of the body; clocks is as for
// block().
#let headed(title, pattern, sub: none, w: 18, body: 8, ports: (), clocks: (), dom: none,
             kind: none) = {
  let h = body + 7
  let (mid, neck) = ((body - h) / 2, body - h / 2)
  let data = h / 2 - mid
  let pd = on-box(w, h, (("in", "west", data), ("out", "east", data)) + ports)
  make(w, h, pd, P => {
    poly(P, rectangle(-w / 2, -h / 2, w / 2, neck), fill: kind-fill(kind))
    head(P, 0, neck, w, 6, dom: dom)
    for c in clocks { notch(P, pd.at(c).slice(0, 2), pd.at(c).at(2)) }
    fill-area(P, (0, mid), pattern, w - 3, body - 2)
  }, title: title, sub: sub, at: (0, neck + 4), room: (w - 1, 5), upright: true)
}

#let scan-chain(title, n: 8, ..args) = headed(title, chain(n: n), ..args)
#let reg-file(title, columns: ("addr", "data"), ..args) = headed(title, entries(..columns),
  body: 10, ..args)

// Converts between a wide and a narrow side, such as a serializer, width converter or packer. lanes
// are the names or the number of parts on the wide side, which split puts in the east.
#let funnel(title, sub: none, w: 16, h: 16, lanes: 4, ports: (), split: false) = {
  let s = if split { -1 } else { 1 }
  let names = if type(lanes) == int { ("",) * lanes } else { lanes }
  let x0 = 1.5 - w / 2
  let x1 = x0 + calc.max(..names.map(n => n.len())) + if type(lanes) == int { 2 } else { 1 }
  make(w, h, on-box(w, h, ports, edge: x => h / 2 - h / 4 * (s * x / w + 0.5)), P => {
    poly(P, ((-s * w / 2, h / 2), (s * w / 2, h / 4), (s * w / 2, -h / 4), (-s * w / 2, -h / 2)))
    for (i, n) in names.enumerate() {
      let y = names.len() - 2 * i
      cell(P, s * x0, y - 2, s * x1, y)
      if n != "" { draw.content(P((s * (x0 + x1) / 2, y - 1)), txt(n)) }
    }
  }, title: title, sub: sub, at: (s * (x1 + w / 2) / 2, 0), room: (w / 2 - x1 - 1, h / 2),
    upright: type(lanes) != int)
}

// Bus interface with groups (name, side the arrows point to, channels) below its title
#let interface(w, h, title, groups, ports: ()) = {
  let pitch = 3.2
  let space = (h - 6 - pitch * groups.map(g => g.last().len() + 1).sum()) / groups.len()
  assert(space >= 0, message: "the channels need a higher interface")
  make(w, h, on-box(w, h, ports), P => {
    poly(P, rectangle(-w / 2, -h / 2, w / 2, h / 2))
    let y = h / 2 - 6 - space / 2
    for (name, side, channels) in groups {
      let s = normal.at(side).at(0)
      draw.content(P((0, y)), txt(name))
      for c in channels {
        y -= pitch
        thin(P, (-2 - 2.5 * s, y), (-2 + 2.5 * s, y), arrow: true)
        draw.content(P((3.2, y)), txt(c))
      }
      y -= pitch + space
    }
  }, title: title, at: (0, h / 2 - 3), room: (w - 1, 4), upright: true)
}

///////////////////////////////
// Registers, latches, RAMs  //
///////////////////////////////

// Register with the middle of its body at (x, y), scaled by k
#let flop(P, x, y, k, dom) = {
  let Q((u, v)) = P((x + k * u, y + k * v))
  poly(Q, rectangle(-2.5, -5, 2.5, 5))
  head(Q, 0, 5, 5, 3, dom: dom)
  notch(Q, (0, 9), "north")
}

// Scale of the registers for single bits and other narrow signals
#let small-flop = 0.6

// Register with control ports on its head
#let reg(small: false, dom: none) = {
  let k = if small { small-flop } else { 1 }
  let control = calc.round(7 * k) - 2 * k   // on the grid when d is
  make(5 * k, 14 * k, (d: (-2.5 * k, -2 * k, "west", none), q: (2.5 * k, -2 * k, "east", none),
    clk: (0, 7 * k, "north", none), en: (-2.5 * k, control, "west", none),
    clr: (2.5 * k, control, "east", none)), P => flop(P, 0, -2 * k, k, dom))
}

// Two registers in series; reset draws the reset synchronizer, which shifts in a 1, with its
// middle stages dotted
#let sync(dom: none, reset: false) = {
  let k = small-flop
  let below = if reset { 3 } else { 0 }
  let (w, h) = (10 * k + 2, 14 * k + below)
  let mid = below + 5 * k - h / 2
  let x = 2.5 * k + 1
  let ports = (q: (w / 2, mid, "east", none))
  if reset { ports.insert("rst", (-w / 2, -h / 2, "west", none)) }
  else { ports.insert("d", (-w / 2, mid, "west", none)) }
  make(w, h, ports, P => {
    for x in (-x, x) {
      flop(P, x, mid, k, dom)
      if reset {
        thin(P, (x, -h / 2), (x, 2 - h / 2))
        bubble(P, (x, 2.5 - h / 2))
      }
    }
    thin(P, (-1, mid), (1, mid), dash: if reset { (0.8pt, 0.8pt) })
    if reset {
      thin(P, (-w / 2, -h / 2), (x, -h / 2))
      draw.content(P((-x, mid)), txt("1"))
    }
  })
}

// Flip-flop or latch with labelled pins
#let ff(latch: false, preset: false, dom: none) = {
  let hh = if preset { 7 } else { 5 }
  let h = hh + 11
  let y0 = -h / 2
  let clk = (-3.5, h / 2 - if preset { 2 } else { 2.5 })
  let ports = (clk: (..clk, "west", none), d: (-3.5, y0 + 7, "west", "D"),
    q: (3.5, y0 + 7, "east", "Q"), qn: (3.5, y0 + 3, "east", "~Q"))
  if preset { ports.insert("set", (-3.5, h / 2 - 5, "west", "SET")) }
  make(7, h, ports, P => {
    poly(P, rectangle(-3.5, y0, 3.5, y0 + 10))
    head(P, 0, y0 + 10, 7, hh, dom: dom)
    if latch { poly(P, rectangle(-3.5, clk.at(1) - 1, -2.25, clk.at(1) + 1)) }
    else { notch(P, clk, "west") }
    draw.content(P((0.8, clk.at(1))), txt("CLK"))
  }, upright: true)
}

// RAM with separate data ports, or one bidirectional port dq
#let ram(dual: true, dom: none) = make(10, 21, (clk: (-5, 8.5, "west", none),
    adr: (-5, 5.5, "west", "ADR"),
    we: (-5, 2.5, "west", "~WE")) +
    if dual { (d: (-5, -5.5, "west", none), q: (5, -5.5, "east", none)) }
    else { (dq: (5, -5.5, "east", none)) }, P => {
  poly(P, rectangle(-5, -10.5, 5, -0.5))
  head(P, 0, -0.5, 10, 10, dom: dom)
  notch(P, (-5, 8.5), "west")
}, title: "RAM", at: (0, -5.5), upright: true)

/////////////
// Buffers //
/////////////

// FIFO open on its input side; lifo moves the output there as well
#let fifo(lifo: false) = make(10, 10,
  if lifo { ("in": (-4, 2, "west", none), out: (-4, -2, "west", none)) }
  else { ("in": (-4, 0, "west", none), out: (5, 0, "east", none)) }, P => {
    draw.rect(P((-5, -5)), P((5, 5)), fill: paper, stroke: none)
    draw.line(P((-5, 5)), P((5, 5)), P((5, -5)), P((-5, -5)), stroke: pen("symbol"))
    for x in (-3, -1, 1, 3) { draw.line(P((x, -3)), P((x, 3)), stroke: pen("symbol")) }
  })

// Addressable buffer filled at run time; adr selects a word through the decoder, dual adds a
// write port
#let array(dual: true) = make(10, 10, (adr: (0, 5, "north", none), out: (5, 0, "east", none)) +
    if dual { ("in": (-5, 0, "west", none)) }, P => {
  poly(P, rectangle(-5, -5, 5, 5))
  for x in (-3, -1, 1, 3) {
    draw.line(P((x, -3.5)), P((x, 2.5)), stroke: pen("symbol"))
    thin(P, (x / 4, 4.5), (x, 3), dash: (0.8pt, 0.8pt))
  }
})

// ROM: words of fixed bits behind the address decoder; adr selects one
#let rom = make(14, 14, (adr: (0, 7, "north", none), out: (7, 0, "east", none)), P => {
  poly(P, rectangle(-7, -7, 7, 7))
  let bits = ((1, 0, 1, 1), (0, 1, 1, 0), (1, 1, 0, 1))
  for c in range(4) {
    let x = -4.5 + 3 * c
    thin(P, (x / 4, 6.5), (x, 5), dash: (0.8pt, 0.8pt))
    for r in range(3) {
      let y = 2.5 - 3 * r
      cell(P, x - 1.3, y - 1.3, x + 1.3, y + 1.3)
      draw.content(P((x, y)), txt(str(bits.at(r).at(c))))
    }
  }
})

// IEC 60617-12 element: a control block with the qualifier over a data block
#let iec(qualifier, control: (), data: (), w: auto, dom: none) = {
  let w = if w == auto { calc.max(12, 2 * calc.ceil((1.7 * qualifier.len() + 2) / 2)) } else { w }
  let rows(ps) = calc.max(1, ..("west", "east").map(d => ps.filter(p => p.at(1) == d).len()))
  let hc = if control == () { 6 } else { 6 + 3 * rows(control) }
  let h = hc + 2 + 3 * rows(data)
  h += calc.rem(h, 2)
  let place(ps, top) = {
    let (out, seen) = ((), (:))
    for p in ps {
      let (n, side) = p.slice(0, 2)
      let i = seen.at(side, default: 0)
      seen.insert(side, i + 1)
      let k = ps.filter(q => q.at(1) == side).len()
      let pos = if side in ("west", "east") { top + 3 * i }
        else { calc.round(w * (i + 1) / (k + 1)) }
      out.push((n, side, pos, p.at(2, default: none)))
    }
    out
  }
  let ports = place(control, 6) + place(data, hc + 2)
  let split = h / 2 - hc
  make(w, h, on-box(w, h, ports), P => {
    if control == () { poly(P, rectangle(-w / 2, -h / 2, w / 2, h / 2)) } else {
      poly(P, rectangle(-w / 2, -h / 2, w / 2, split))
      head(P, 0, split, w, hc - 1, dom: dom)
    }
  }, title: qualifier, at: (0, h / 2 - 2.3), room: (w - 1, 3.4), upright: control != ())
}

// IEC memories: synchronous RAM written at G1 and clock 1C2, and ROM; size as "20 × 64b"
#let iec-ram(size, words, dom: none) = iec("RAM " + size, dom: dom,
  control: (("adr", "west", "A 0/" + str(words - 1)), ("we", "west", "G1"), ("clk", "west", "1C2")),
  data: (("d", "west", "A,2D"), ("q", "east", "A")))
#let iec-rom(size, words, dom: none) = iec("ROM " + size, dom: dom,
  control: (("adr", "west", "A 0/" + str(words - 1)),), data: (("q", "east", "A"),))
// IEC FIFO: push and pop count the fill level up and down; valid and ready show it
#let iec-fifo(size, depth, dom: none) = iec("FIFO " + size, dom: dom,
  control: (("push", "west", "C1/CT+"), ("pop", "west", "CT−"), ("valid", "east", "CT>0"),
    ("ready", "east", "CT<" + str(depth))), data: (("d", "west", "1D"), ("q", "east", none)))

// CDC FIFO: slots and clock notches in the colours of the two domains, title in an opaque head
#let cdc-fifo(title, sub: "cdc_fifo_gray", src: none, dst: none, ports: ()) = {
  let pd = (("in"): (-9, -3.5, "west", none), out: (9, -3.5, "east", none))
  for (n, side, dy) in ports {
    pd.insert(n, (if side == "west" { -9 } else { 9 }, -3.5 + dy, side, none))
  }
  make(18, 15, pd, P => {
    for (s, dom) in ((-1, src), (1, dst)) {
      draw.rect(P((0, -7.5)), P((s * 9, 0.5)), fill: accent(dom), stroke: none)
      for x in (2.2, 4, 5.8) {
        draw.line(P((s * x, -5.6)), P((s * x, -1.4)), stroke: pen("symbol"))
      }
      notch(P, (s * 7.6, -7.5), "south")
    }
    draw.line(P((0, -7.5)), P((0, 0.5)), stroke: pen("symbol", dash: (2pt, 1.5pt)))
    draw.rect(P((-9, -7.5)), P((9, 0.5)), stroke: pen("symbol", join: "miter"))
    head(P, 0, 0.5, 18, 6)
  }, title: title, sub: sub, at: (0, 4.5), room: (17, 5), upright: true)
}

/////////////////////
// Gates and muxes //
/////////////////////

#let buf(inv: false) = {
  let w = if inv { 5.375 } else { 4.375 }
  make(w, 5, ("in": (-w / 2, 0, "west", none), out: (w / 2, 0, "east", none)), P => {
    poly(P, ((-w / 2, 2.5), (-w / 2 + 4.375, 0), (-w / 2, -2.5)))
    if inv { bubble(P, (w / 2 - 0.5, 0)) }
  })
}

// Box gate with n inputs in0..: op is "&", "≥1", "=1" or "1"
#let gate(op, n: 2, inv: false) = {
  let h = calc.max(4 * n, 6)
  let w = if inv { 7 } else { 6 }
  let ports = (out: (w / 2, 0, "east", none))
  for i in range(n) { ports.insert("in" + str(i), (-w / 2, 2 * (n - 1) - 4 * i, "west", none)) }
  make(w, h, ports, P => {
    poly(P, rectangle(-w / 2, -h / 2, -w / 2 + 6, h / 2))
    if inv { bubble(P, (w / 2 - 0.5, 0)) }
  }, title: op, at: (-w / 2 + 3, 0), room: (5, h - 1))
}

#let clock-gate(dom: none) = make(7, 8, (clk: (-3.5, 0, "west", none), en: (0, 4, "north", "EN"),
    out: (3.5, 0, "east", none)), P => {
  poly(P, rectangle(-3.5, -4, 3.5, 4))
  notch(P, (-3.5, 0), "west", fill: accent(dom))
  draw.content(P((0.8, 0)), txt("CLK"))
}, upright: true)

// All muxes share the template's width, input pitch and taper, and print every select value
// Wide enough for its select values, in even widths so the ports stay on the grid
#let mux(n, values: auto, sel: "south", split: false) = {
  let values = if values == auto { range(n).map(str) } else { values }
  let w = 2 * calc.ceil((1.5 + 1.2 * calc.max(..values.map(v => v.len()))) / 2)
  let w = calc.max(w, 4)
  let h = calc.max(4 * n, 9)
  let edge = x => h / 2 - 2.5 * (if split { w / 2 - x } else { x + w / 2 }) / w
  let many = range(n).map(i => (
    (if split { "out" } else { "in" }) + str(i), if split { "east" } else { "west" },
    h / 2 - 2 * (n - 1) + 4 * i, values.at(i)))
  let one = if split { ("in", "west", h / 2) } else { ("out", "east", h / 2) }
  let s = if split { -1 } else { 1 }
  make(w, h, on-box(w, h, many + (one, ("sel", sel, w / 2)), edge: edge), P => poly(P,
    ((-w / 2 * s, h / 2), (w / 2 * s, h / 2 - 2.5), (w / 2 * s, -h / 2 + 2.5),
     (-w / 2 * s, -h / 2))))
}
#let demux = mux.with(split: true)

////////////////
// Arithmetic //
////////////////

// Template shapes flow south; flow() maps their x (right) and y (down) to the east-facing frame
#let flow((x, y)) = (y, -x)

// V-notched shape of adders and ALUs; small is the compact adder, op adds a control port
#let alu(title, small: false, op: false) = {
  let (top, bottom, h, k, i) = if small { (4.5, 3, 5, 1, 3) } else { (7, 4, 7, 2, 4) }
  let ports = (a: (-h / 2, i, "west", none), b: (-h / 2, -i, "west", none),
    out: (h / 2, 0, "east", none))
  if op { ports.insert("op", (0, (top + bottom) / 2, "north", none)) }
  make(h, 2 * top, ports, P => poly(P, ((bottom, h / 2), (top, -h / 2), (1, -h / 2),
    (0, -h / 2 + k), (-1, -h / 2), (-top, -h / 2), (-bottom, h / 2)).map(flow)),
    title: title, at: (1, 0))
}
#let adder = alu.with("+")

// Scooped shape of comparators: op is "≥", "=", "≠", ..
#let compare(op) = make(7, 14, (a: (-2.5, 4, "west", none), b: (-2.5, -4, "west", none),
    out: (3.5, 0, "east", none)), P => {
  let scoop(x) = draw.bezier(P(flow((x + 2, -3.5))), P(flow((x - 2, -3.5))),
    P(flow((x + 0.5, -2.1))),
    P(flow((x - 0.5, -2.1))))
  draw.merge-path(close: true, fill: paper, stroke: pen("symbol", join: "miter"), {
    draw.line(..((-7, -3.5), (-4, 3.5), (4, 3.5), (7, -3.5), (6, -3.5)).map(p => P(flow(p))))
    scoop(4)
    draw.line(P(flow((2, -3.5))), P(flow((-2, -3.5))))
    scoop(-4)
  })
}, title: op, at: (0.8, 0))

#let multiplier = make(12, 14, (a: (-6, 4, "west", none), b: (-6, -4, "west", none),
    hi: (6, 4, "east", none), lo: (6, -4, "east", none)), P => poly(P, ((-7, 6), (-1, 6), (0, 4),
  (1, 6), (7, 6), (4, 0), (7, -6), (1, -6), (0, -4), (-1, -6), (-7, -6), (-4, 0)).map(flow)),
  title: "×")

// Increment, or any other constant added
#let increment(title: "+1") = make(8, 7, ("in": (-3, 0, "west", none), out: (4, 0, "east", none)),
  P => poly(P, ((0, 4), (-3.5, 3), (-3.5, -4), (0, -3), (3.5, -4), (3.5, 3)).map(flow)),
  title: title, at: (0.5, 0))

// Curved arrow of the shift symbols towards template side s
#let hook(P, s) = {
  draw.bezier(P(flow((0, -0.9))), P(flow((1.2 * s, 0.4))), P(flow((0, 0.1))),
    P(flow((0.5 * s, 0.4))),
    stroke: pen("detail"))
  thin(P, flow((1.2 * s, 0.4)), flow((2.4 * s, 0.4)), arrow: true)
}

// Shift by a constant to template side s: -1 left, 1 right
#let shift(s) = make(5, 10, ("in": (-2.5, 0, "west", none), out: (2.5, 0, "east", none)), P => {
  let k = 1.25 * s
  poly(P, ((-3.75 - k, -2.5), (3.75 - k, -2.5), (3.75 + k, 2.5), (-3.75 + k, 2.5)).map(flow))
  hook(P, s)
})

// Controllable shift of one input, or of the two concatenated inputs a and b
#let shifter(n: 1) = make(5, 10, (out: (2.5, 0, "east", none), n: (0, 3.75, "north", none),
    s: (0, -3.75, "south", none)) + if n == 1 { ("in": (-2.5, 0, "west", none)) }
    else { (a: (-2.5, 2, "west", none), b: (-2.5, -2, "west", none)) }, P => {
  poly(P, ((-5, -2.5), (5, -2.5), (3.75, 0), (5, 2.5), (-5, 2.5), (-3.75, 0)).map(flow))
  hook(P, -1)
  hook(P, 1)
})

// Half adder, or full adder with carry input
#let bit-adder(full: false) = make(9, 8, (a: (2, 4, "north", "A"), b: (-2, 4, "north", "B"),
    s: (0, -4, "south", "S"), co: (4.5, 0, "east", "CO")) +
    if full { (ci: (-3.5, 0, "west", "CI")) }, P => poly(P,
  ((-4.5, 4), (3.5, 4), (4.5, 0), (3.5, -4), (-4.5, -4)) + if full { ((-3.5, 0),) }),
  title: "+")

///////////////////
// Other symbols //
///////////////////

#let node(op) = make(7, 7, ("in": (-3.5, 0, "west", none), out: (3.5, 0, "east", none),
    n: (0, 3.5, "north", none), s: (0, -3.5, "south", none)),
  P => draw.circle(P((0, 0)), radius: 3.5, fill: paper, stroke: pen("symbol")), title: op)

#let lut = block(10, 10, title: "LUT", ports: (("in", "west", 5), ("out", "east", 5)))

#let delay(title: "tpd") = make(11, 4, ("in": (-5.5, 0, "west", none),
    out: (5.5, 0, "east", none)),
  P => draw.rect(P((-5.5, -2)), P((5.5, 2)), radius: 1.99, fill: paper, stroke: pen("symbol")),
  sub: title, room: (10, 3.7))

#let cloud(title: none) = make(11, 12, ("in": (-5.3, 0, "west", none), out: (4.1, 0, "east", none)),
  P => draw.hobby(..((-5.3, 0), (-4.9, 2.6), (-3.3, 3.2), (-1.4, 4.9), (2.6, 5.6), (3.9, 4.6),
    (5.4, 2.8), (4.1, 0), (4.4, -3.9), (1.5, -4.2), (-1.4, -4.9), (-4.4, -5), (-4.9, -2)).map(P),
    close: true, fill: paper, stroke: pen("symbol")), title: title, room: (8, 8))

///////////
// Wires //
///////////

// Rectilinear wire through points; kind "bus" is thick, color takes a domain name or a colour
#let weight = (sig: "wire", vec: "vec", bus: "bus")
#let wire(..pts, kind: "sig", color: none, arrow: false, both: false, dash: none) = {
  assert(kind in weight, message: "wire kind is \"sig\", \"vec\" or \"bus\", not " + repr(kind))
  grouped(("wire", ..pts.pos().filter(p => type(p) == str)).join(" "), {
    let c = ink(color)
    let m = (sig: 1.5, vec: 1.9, bus: 2.4).at(kind)
    let mark = (fill: c, length: m, width: m, stroke: (paint: c, thickness: 0pt))
    if arrow or both { mark.insert("end", ">") }
    if both { mark.insert("start", ">") }
    draw.line(..pts.pos(), mark: mark,
      stroke: pen(weight.at(kind), color: color, dash: dash, join: "miter"))
    draw.get-ctx(ctx => {
      let ps = pts.pos().map(p => resolve(ctx, p))
      record("wire", ps)
      if arrow or both { record("arrow", ps.last()) }
      if both { record("arrow", ps.first()) }
    })
  })
}

// Rectilinear routes between two points, for wire(..hvh(a, b))
#let hv(a, b) = (a, (a, "-|", b), b)
#let vh(a, b) = (a, (a, "|-", b), b)
#let hvh(a, b, x: none) = {
  let m = if x == none { (a, 50%, b) } else { (x, 0) }
  (a, (m, "|-", a), (m, "|-", b), b)
}

// Junction of wires; every T-junction needs one
#let dot(pt, color: none) = {
  draw.circle(pt, radius: 0.6, fill: ink(color), stroke: none)
  draw.get-ctx(ctx => record("dot", resolve(ctx, pt)))
}

// Width of a plain data bus; bundles of unrelated signals get none
#let width(pt, n, color: none) = {
  grouped("width " + str(n), {
    draw.line((rel: (-0.6, -1.1), to: pt), (rel: (0.6, 1.1), to: pt),
      stroke: pen("detail", color: color))
    note((rel: (0.3, 0.9), to: pt), str(n), anchor: "south-west", pad: 0.2, color: color)
  })
}

// Constant on a port, with the condition that selects it
#let const(pt, value, side: "east") = {
  grouped("const " + value, {
    let (nx, ny) = normal.at(side)
    let end = (rel: (nx * 3, ny * 3), to: pt)
    wire(end, pt, arrow: false)
    note(end, value, anchor: side-of("west", side))
  })
}

// Port flag with its tip on the wire end pt; side is where the flag and name lie.
// kind is "in" (drives the wire), "out" or "inout".
#let flag(pt, name, kind: "in", side: "west", color: none) = {
  grouped("port " + name, {
    // Centred on the boundary point pt, pointing in or out across it
    let (nx, ny) = normal.at(side)
    let p(x, y) = (rel: (nx * (x - 1.3) - ny * y, ny * (x - 1.3) + nx * y), to: pt)
    let shape = if kind == "in" { (p(0, 0), p(0.75, 0.75), p(2.6, 0.75),
      p(2.6, -0.75), p(0.75, -0.75)) }
      else if kind == "out" { (p(0, 0.75), p(1.85, 0.75), p(2.6, 0), p(1.85, -0.75), p(0, -0.75)) }
      else { (p(0, 0), p(0.75, 0.75), p(1.85, 0.75), p(2.6, 0), p(1.85, -0.75), p(0.75, -0.75)) }
    draw.line(..shape, close: true, fill: paper, stroke: pen("detail", color: color))
    let away = (west: "east", east: "west", north: "south", south: "north").at(side)
    note(p(2.6, 0), name, anchor: away, color: color)
    draw.get-ctx(ctx => record("flag", resolve(ctx, pt)))
  })
}

// Pin on a macro edge with its name inside, above the wire
#let pin(pt, name) = {
  grouped("pin " + name, {
    draw.rect((rel: (-0.6, -0.6), to: pt), (rel: (0.6, 0.6), to: pt), fill: paper,
      stroke: pen("detail"))
    note((rel: (-0.8, 0.5), to: pt), name, anchor: "south-east")
  })
}

////////////
// Layout //
////////////

// Clock or power domain; clk is the height where its clock enters on the left
// A clock domain, or with dom: none a module boundary that lets the domain show through
#let region(a, b, title, dom: "sys", sub: none, clk: none) = {
  grouped("region " + title, {
    draw.rect(a, b, fill: if dom != none { tint(dom) }, radius: 1.5,
      stroke: pen("detail", color: dom, dash: "dashed"))
    let corner = (a, "|-", b)
    note((rel: (1, -1), to: corner), title, anchor: "north-west", size: heading-size,
      weight: "bold", color: dom)
    if sub != none { note((rel: (1, -3.9), to: corner), sub, anchor: "north-west", color: dom) }
    if clk != none {
      let (x, _) = a
      draw.line((x, clk + 1.25), (x + 2.5, clk), (x, clk - 1.25), close: true, fill: accent(dom),
        stroke: pen("symbol", color: dom))
    }
    record("frame", (a, b))
  })
}

// Bracket over a range of columns, for the layer bar
#let span(x0, x1, y, title, color: none) = {
  grouped("span " + title, {
    draw.line((x0, y - 1.5), (x0, y), (x1, y), (x1, y - 1.5),
      stroke: pen("symbol", color: color))
    note(((x0 + x1) / 2, y), title, anchor: "south", pad: 1, size: heading-size, weight: "bold",
      color: color)
  })
}

// Rows of (kind, colour, text); kind is a wire kind or "dash"
#let legend(at, rows) = grouped("legend", for (i, (kind, color, body)) in rows.enumerate() {
  let (x, y) = (at.at(0), at.at(1) - 3.5 * i)
  draw.line((x, y), (x + 6, y), stroke: pen(weight.at(kind, default: "wire"), color: color,
    dash: if kind == "dash" { "dashed" } else { none }))
  note((x + 7, y), body, anchor: "west")
})

//////////
// Lint //
//////////

// Overlap of the segment a-b with box r shrunk by m; negative when they do not meet
#let inside(a, b, r, m) = {
  let (x0, x1) = (calc.min(a.at(0), b.at(0)), calc.max(a.at(0), b.at(0)))
  let (y0, y1) = (calc.min(a.at(1), b.at(1)), calc.max(a.at(1), b.at(1)))
  let dx = calc.min(x1, r.x1 - m) - calc.max(x0, r.x0 + m)
  let dy = calc.min(y1, r.y1 - m) - calc.max(y0, r.y0 + m)
  if dx < 0 or dy < 0 { -1 } else { calc.max(dx, dy) }
}

#let overlap(a, b, m) = (calc.min(a.x1, b.x1) - calc.max(a.x0, b.x0) > m
  and calc.min(a.y1, b.y1) - calc.max(a.y0, b.y0) > m)

#let findings(r) = {
  let out = r.text
  let show-pt(p) = "(" + str(calc.round(p.at(0), digits: 2)) + ", " + str(calc.round(p.at(1),
    digits: 2)) + ")"
  let near(a, b) = calc.abs(a - b) < 0.01
  let segs = ()
  for (i, w) in r.wire.enumerate() {
    for k in range(w.len() - 1) {
      segs.push((a: w.at(k), b: w.at(k + 1), wire: i, first: k == 0, last: k == w.len() - 2))
    }
  }
  for s in segs {
    let at = show-pt(s.a) + "-" + show-pt(s.b)
    let (dx, dy) = (s.a.at(0) - s.b.at(0), s.a.at(1) - s.b.at(1))
    if not near(dx, 0) and not near(dy, 0) { out.push("slanted wire " + at) }
    else {
      let c = if near(dx, 0) { s.a.at(0) } else { s.a.at(1) }
      if not near(dx + dy, 0) and not near(c, calc.round(c)) { out.push("off-grid wire " + at) }
    }
    for b in r.box {
      // A wire may enter the box of a tapered symbol only to reach its port
      let own = (s.first and inside(s.a, s.a, b, -0.1) >= 0) or (s.last and inside(s.b, s.b,
        b, -0.1) >= 0)
      if inside(s.a, s.b, b, 0.2) > if own { 5 } else { -0.5 } {
        out.push("wire " + at + " through " + b.id)
      }
    }
    for n in r.note {
      if inside(s.a, s.b, n, 0) >= 0 { out.push("wire " + at + " through text " + n.id) }
    }
    for t in segs {
      if t.wire <= s.wire { continue }
      for (i, j) in ((0, 1), (1, 0)) {
        if near(s.a.at(i), s.b.at(i)) and near(t.a.at(i), t.b.at(i)) and near(s.a.at(i),
          t.a.at(i)) {
          let lo(q) = calc.min(q.a.at(j), q.b.at(j))
          let hi(q) = calc.max(q.a.at(j), q.b.at(j))
          if calc.min(hi(s), hi(t)) - calc.max(lo(s), lo(t)) > 0.1 {
            out.push("wires overlap " + at + " and " + show-pt(t.a) + "-" + show-pt(t.b))
          }
        }
      }
    }
  }
  for (i, w) in r.wire.enumerate() {
    for p in (w.first(), w.last()) {
      let hits = segs.any(s => s.wire != i and inside(p, p, (x0: calc.min(s.a.at(0), s.b.at(0)),
        x1: calc.max(s.a.at(0), s.b.at(0)), y0: calc.min(s.a.at(1), s.b.at(1)),
        y1: calc.max(s.a.at(1), s.b.at(1))), -0.01) >= 0)
      let dotted = r.dot.any(d => near(d.at(0), p.at(0)) and near(d.at(1), p.at(1)))
      if hits and not dotted { out.push("junction without dot at " + show-pt(p)) }
    }
  }
  for (i, a) in r.box.enumerate() {
    for b in r.box.slice(i + 1) {
      if overlap(a, b, 0) { out.push("symbols overlap: " + a.id + ", " + b.id) }
      // Large symbols keep a gap a reader can see; small cells may abut
      else if calc.min(a.x1 - a.x0, a.y1 - a.y0, b.x1 - b.x0, b.y1 - b.y0) >= 8 and overlap(
        (x0: a.x0 - 1.5, x1: a.x1 + 1.5, y0: a.y0 - 1.5, y1: a.y1 + 1.5), b, 0) {
        out.push("symbols closer than 3 units: " + a.id + ", " + b.id)
      }
    }
    for n in r.note { if overlap(a, n, 0) { out.push("text " + n.id + " on symbol " + a.id) } }
  }
  for (i, a) in r.note.enumerate() {
    for b in r.note.slice(i + 1) {
      if overlap(a, b, 0) { out.push("texts overlap: " + a.id + ", " + b.id) }
    }
    for ((x0, y0), (x1, y1)) in r.frame {
      for (p, q) in (((x0, y0), (x0, y1)), ((x1, y0), (x1, y1)), ((x0, y0), (x1, y0)),
                     ((x0, y1), (x1, y1))) {
        if inside(p, q, a, 0) >= 0 { out.push("text " + a.id + " on a region border") }
      }
    }
  }
  // Ports sit on a module or region boundary, and the flag shows the direction without an arrow
  let fr = r.frame.map(((a, b)) => (x0: calc.min(a.at(0), b.at(0)), x1: calc.max(a.at(0),
    b.at(0)), y0: calc.min(a.at(1), b.at(1)), y1: calc.max(a.at(1), b.at(1))))
  for f in r.flag {
    if r.arrow.any(a => near(a.at(0), f.at(0)) and near(a.at(1), f.at(1))) {
      out.push("arrow into port flag at " + show-pt(f) + ": draw that wire with arrow: false")
    }
    if fr.len() > 0 {
      let on(b) = ((near(f.at(0), b.x0) or near(f.at(0), b.x1)) and b.y0 - 0.01 <= f.at(1)
        and f.at(1) <= b.y1 + 0.01) or ((near(f.at(1), b.y0) or near(f.at(1), b.y1))
        and b.x0 - 0.01 <= f.at(0) and f.at(0) <= b.x1 + 0.01)
      if not fr.any(on) {
        out.push("port flag off the boundary at " + show-pt(f) + ": put it on a region edge")
      }
    }
  }
  out.dedup()
}

// Canvas on the template grid; rtlfig prints the findings from the <lint> metadata
#let schematic(body) = {
  set page(width: auto, height: auto, margin: 8pt, fill: rgb(theme.color.page))
  canvas(length: theme.grid * 1pt, {
    body
    draw.get-ctx(ctx => {
      let r = ctx.rtl
      let b = r.box.first()
      draw.content((b.x0, b.y0), [#metadata(findings(r)) <lint>])
    })
  })
}
