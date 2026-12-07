# rtlfig API

All sizes are grid units (3 pt). Symbols are values; `put` draws them. Ports become anchors
`"id.port"` that wires can use. The first of several ports is always the top or left one.
`examples/symbols/symbols.png` shows every symbol below.

## Canvas, placement and groups

| Call | Use |
|---|---|
| `schematic({ ... })` | The figure: a page fitted to the drawing, on the grid, with the lint. One per file. |
| `put(id, symbol, at: (x, y), anchor: "center", dir: "east", name: none, name-at: "south")` | Places `symbol` so that its port or box anchor (`"north-west"`, ...) `anchor` lies on `at`, facing `dir`. `name` is printed outside, on side `name-at`. Upright symbols (text in a head) face only east or west. |
| `section(name, { ... })` | Named group in the SVG; the outermost ones are Inkscape layers. |
| `grouped(name, { ... })` | Named group without a layer. |

## Annotations

| Call | Use |
|---|---|
| `note(pt, text, anchor: "center", pad: 0.8, size: small-size, weight: "regular", color: none)` | Text whose `anchor` side touches `pt` (with a small gap); checked by the lint. |
| `region(a, b, title, dom: "sys", sub: none, clk: none)` | Shaded clock or power domain from corner `a` to `b`; `clk` is the height where its clock triangle sits on the left edge. With `dom: none`, an unfilled module boundary. Draw regions first, domains before modules. |
| `span(x0, x1, y, title, color: none)` | Bracket over columns, e.g. module names above the regions. |
| `legend(at, ((kind, color, text), ...))` | Line samples; `kind` is a wire kind or `"dash"`. |
| `flag(pt, name, kind: "in", side: "west", color: none)` | Port, centred on `pt`, which must lie on a region edge (the lint checks it); `kind` is `"in"`, `"out"` or `"inout"`; `side` is the edge it sits on, `"west"`, `"east"`, `"north"` or `"south"`, and the name lies outside. The wire ends at `pt` without an arrow. |
| `pin(pt, name)` | Pin on a macro edge. |
| `const(pt, value, side: "east")` | Constant on a 3-unit stub driving a port; write `value` as a SystemVerilog literal. |

## Wires

| Call | Use |
|---|---|
| `wire(p0, p1, ..., kind: "sig", color: none, arrow: false, both: false, dash: none)` | Wire through points or anchors, `arrow: true` for an arrowhead at the end; consecutive points must share x or y. `kind`: `"sig"` thin (single bit), `"vec"` medium (multi-bit), `"bus"` thick (wide data). `color` only for clocks. |
| `hv(a, b)`, `vh(a, b)` | One-bend routes: `wire(..hv(a, b))`. |
| `hvh(a, b, x: none)` | Two-bend route, with the vertical segment at `x` (default halfway). |
| `dot(pt, color: none)` | Junction; every T-junction needs one. |
| `width(pt, n, color: none)` | Width mark on a data bus. |

Points are `(x, y)`, anchors `"id.port"`, or CeTZ expressions such as `(a, "-|", b)` =
(b.x, a.y), `(a, "|-", b)` = (a.x, b.y), `(rel: (dx, dy), to: p)`.

## Symbols and their ports

Ports listed as `name` (side, facing east). `dom` is the clock domain (a name under `[domain]`
in the theme: `sys`, `tx`, `rx`, `analog`, `scan`).
`ports: ((name, side, pos[, label]), ...)` adds ports to boxes, with `pos` measured from the top
(west and east sides) or from the left (north and south).

**Storage and synchronization**

| Symbol | Ports | Notes |
|---|---|---|
| `reg(small: false, dom: none)` | `d` W, `q` E, `clk` N, `en` W (head), `clr` E (head) | `small: true` for single bits and narrow signals. |
| `sync(dom: none, reset: false)` | `d` W, `q` E; with `reset`: `rst` W | Two-flop synchronizer; `reset` draws a reset synchronizer. |
| `ff(latch: false, preset: false, dom: none)` | `clk`, `d`, `set` W; `q`, `qn` E | Flip-flop or latch with pin names; upright. |
| `ram(dual: true, dom: none)` | `clk`, `adr`, `we`, `d` W; `q` E (or `dq` E) | Upright. |
| `fifo(lifo: false)` | `in` W, `out` E (LIFO: both W) | |
| `array(dual: true)` | `adr` N, `out` E, `in` W | Addressable buffer filled at run time; wire the address or select into `adr`. |
| `rom` | `adr` N, `out` E | ROM, words fixed at design time. |
| `iec(qualifier, control: (), data: (), w: auto, dom: none)` | as given | IEC 60617-12 element: a common control block with the qualifying symbol and the common inputs, on a data block with the per-section ports. Ports are `(name, side[, label])`, label in dependency notation (`A 0/15`, `G1`, `1C2`, `A,2D`), placed 3 units apart in order. |
| `iec-ram(size, words)`, `iec-rom(size, words)` | `adr`, `we`, `clk` W (control); `d` W, `q` E (data) | IEC RAM and ROM (ROM: `adr`, `q` only); `size` as `"20 × 64b"`. |
| `iec-fifo(size, depth)` | `push`, `pop` W, `valid`, `ready` E (control); `d` W, `q` E | IEC FIFO. |
| `cdc-fifo(title, sub: "cdc_fifo_gray", src: none, dst: none, ports: ())` | `in` W, `out` E; `ports: ((name, side, dy),)` | Straddles a boundary; halves in the two domain colours. |

**Logic**

| Symbol | Ports | Notes |
|---|---|---|
| `buf(inv: false)` | `in` W, `out` E | Inverter width is off the grid: place it by a port. |
| `gate(op, n: 2, inv: false)` | `in0`.. W, `out` E | `op`: `"&"` AND, `"≥1"` OR, `"=1"` XOR, `"1"` buffer; `inv` negates. With 2 inputs the ports are 2 units above and below the centre. |
| `mux(n, values: auto, sel: "south")` | `in0`.. W, `out` E, `sel` | `values` names the select value of each input; the width grows to fit them (4, 6, 8...). `demux(n)`: `in` W, `out0`.. E. |
| `clock-gate(dom: none)` | `clk` W, `en` N, `out` E | Upright. |
| `adder()`, `alu(title, small: false, op: false)` | `a`, `b` W, `out` E, `op` N | |
| `compare(op)` | `a`, `b` W, `out` E | `op`: `"≥"`, `"="`, ... |
| `multiplier` | `a`, `b` W, `hi`, `lo` E | A value, no call. |
| `increment(title: "+1")` | `in` W, `out` E | |
| `shift(s)`, `shifter(n: 1)` | `in` (or `a`, `b`) W, `out` E; shifter: `n` N, `s` S | `s` = -1 left, 1 right. |
| `bit-adder(full: false)` | `a`, `b` N, `s` S, `co` E, `ci` W | |
| `node(op)` | `in` W, `out` E, `n` N, `s` S | Circle, e.g. a sum. |
| `lut`, `delay(title: "tpd")`, `cloud(title: none)` | `in` W, `out` E | `lut` is a value, no call. |

**Blocks**

| Symbol | Notes |
|---|---|
| `block(w, h, title:, sub:, pattern:, ports:, clocks: (), optional: false, kind: none)` | Rounded box; size defaults to 16 × 14. `pattern` draws an icon above the title; `clocks` names ports that get a clock notch; `optional` dashes the outline; `kind` fills it by function: `"core"`, `"memory"`, `"interconnect"`, `"accelerator"`, `"peripheral"`, `"background"`. No `dom`: a block's clock domain is the region it is in. |
| `fsm(w, h, title:, sub:, pattern:, ports:, dom:, kind:)` | State machine: corners in the domain colour, `kind` fill as for `block`. `sub` is a string or a list of lines. |
| `headed(title, pattern, sub:, w: 18, body: 8, ports:, clocks:, dom:, kind:)` | Title in a coloured control head, pattern in the body; ports `in` and `out` at the body middle. Upright. |
| `scan-chain(title, n: 8, ...)`, `reg-file(title, columns: ("addr", "data"), ...)` | `headed` with a chain or a table. |
| `funnel(title, sub:, w: 16, h: 16, lanes: 4, ports:, split: false)` | Serializer, width converter or packer; `lanes` is a count or names, on the west side (east with `split`). |
| `interface(w, h, title, groups, ports:)` | Bus port with `(name, arrow side, channels)` groups. |

**Patterns** (for `block`, `fsm` and `headed`). Functions, called even without arguments
(`pattern: slots()`): `slots(n:)`, `queues(..names, depth:)`, `ring(..pointers, depth:)`,
`entries(..names, rows:)`, `chain(n:)`, `fields(..names, added:, removed:)` (at least one
name), `frame(check:)`, `steps(limit:)`, `bits(value)`, `window(n:, first:, last:)`,
`counter(up:)` (counter), `xbar(n:)` (crossbar), `arbiter(n:)` (arbitration), `fan(n:, merge:)`
(demux, or mux with `merge: true`), `connector(..rows)` (pin connector, default VGA 5/5/5), `words(n:)`
(addressed storage: memory, ROM, program buffer), `storage(fixed:)` (the `array` symbol as an
icon; `fixed: true` the `rom` symbol).
Values, used
without parentheses (`pattern: drop`): `drop`, `clock-wave`, `pll-loop`, `split` (splitter),
`realign` (byte shift), `bridge` (protocol conversion), `cut` (pipeline cut), `usb` (USB). `queues`,
`ring`, `entries` and `slots` need the taller body of `headed`.

## Sizes and port offsets

Size (w × h) and port positions relative to the centre, facing east, in grid units. Facing
west mirrors x; facing north or south rotates. `put(id, s, at: p, anchor: "d")` puts port `d` on
`p`, so a symbol placed by a port on the grid has all its ports on the grid only if their
offsets differ by whole units; otherwise place it by the port its wire needs.
Boxes (`block`, `fsm`, `headed`, `funnel`, `interface`) have the size you give and only the
ports you list.

| Symbol | Size | Ports |
|---|---|---|
| `reg()` | 5 × 14 | `d` (-2.5, -2), `q` (2.5, -2), `clk` (0, 7), `en` (-2.5, 5), `clr` (2.5, 5) |
| `reg(small: true)` | 3 × 8.4 | `d` (-1.5, -1.2), `q` (1.5, -1.2), `clk` (0, 4.2), `en` (-1.5, 2.8), `clr` (1.5, 2.8) |
| `sync()` | 8 × 8.4 | `q` (4, -1.2), `d` (-4, -1.2) |
| `sync(reset: true)` | 8 × 11.4 | `q` (4, 0.3), `rst` (-4, -5.7) |
| `ff()` | 7 × 16 | `clk` (-3.5, 5.5), `d` (-3.5, -1), `q` (3.5, -1), `qn` (3.5, -5) |
| `ff(preset: true)` | 7 × 18 | `clk` (-3.5, 7), `d` (-3.5, -2), `q` (3.5, -2), `qn` (3.5, -6), `set` (-3.5, 4) |
| `ram()` | 10 × 21 | `clk` (-5, 8.5), `adr` (-5, 5.5), `we` (-5, 2.5), `d` (-5, -5.5), `q` (5, -5.5) |
| `ram(dual: false)` | 10 × 21 | `clk` (-5, 8.5), `adr` (-5, 5.5), `we` (-5, 2.5), `dq` (5, -5.5) |
| `fifo()` | 10 × 10 | `in` (-4, 0), `out` (5, 0) |
| `array()` | 10 × 10 | `adr` (0, 5), `out` (5, 0), `in` (-5, 0) |
| `rom` | 14 × 14 | `adr` (0, 7), `out` (7, 0) |
| `cdc-fifo(..)` | 18 × 15 | `in` (-9, -3.5), `out` (9, -3.5) |
| `buf()` | 4.38 × 5 | `in` (-2.19, 0), `out` (2.19, 0) |
| `buf(inv: true)` | 5.38 × 5 | `in` (-2.69, 0), `out` (2.69, 0) |
| `gate(op)` | 6 × 8 | `out` (3, 0), `in0` (-3, 2), `in1` (-3, -2) |
| `gate(op, n: 3)` | 6 × 12 | `out` (3, 0), `in0` (-3, 4), `in1` (-3, 0), `in2` (-3, -4) |
| `clock-gate()` | 7 × 8 | `clk` (-3.5, 0), `en` (0, 4), `out` (3.5, 0) |
| `mux(2)` | 4 × 9 | `in0` (-2, 2), `in1` (-2, -2), `out` (2, 0), `sel` (0, -3.25) |
| `mux(3)` | 4 × 12 | `in0` (-2, 4), `in1` (-2, 0), `in2` (-2, -4), `out` (2, 0), `sel` (0, -4.75) |
| `mux(4)` | 4 × 16 | `in0` (-2, 6), `in1` (-2, 2), `in2` (-2, -2), `in3` (-2, -6), `out` (2, 0), `sel` (0, -6.75) |
| `demux(2)` | 4 × 9 | `out0` (2, 2), `out1` (2, -2), `in` (-2, 0), `sel` (0, -3.25) |
| `adder()` | 7 × 14 | `a` (-3.5, 4), `b` (-3.5, -4), `out` (3.5, 0) |
| `adder(small: true)` | 5 × 9 | `a` (-2.5, 3), `b` (-2.5, -3), `out` (2.5, 0) |
| `alu(..)` | 7 × 14 | `a` (-3.5, 4), `b` (-3.5, -4), `out` (3.5, 0), `op` (0, 5.5) |
| `compare(op)` | 7 × 14 | `a` (-2.5, 4), `b` (-2.5, -4), `out` (3.5, 0) |
| `multiplier` | 12 × 14 | `a` (-6, 4), `b` (-6, -4), `hi` (6, 4), `lo` (6, -4) |
| `increment()` | 8 × 7 | `in` (-3, 0), `out` (4, 0) |
| `shift(s)` | 5 × 10 | `in` (-2.5, 0), `out` (2.5, 0) |
| `shifter()` | 5 × 10 | `out` (2.5, 0), `n` (0, 3.75), `s` (0, -3.75), `in` (-2.5, 0) |
| `bit-adder()` | 9 × 8 | `a` (2, 4), `b` (-2, 4), `s` (0, -4), `co` (4.5, 0) |
| `bit-adder(full: true)` | 9 × 8 | `a` (2, 4), `b` (-2, 4), `s` (0, -4), `co` (4.5, 0), `ci` (-3.5, 0) |
| `node(op)` | 7 × 7 | `in` (-3.5, 0), `out` (3.5, 0), `n` (0, 3.5), `s` (0, -3.5) |
| `lut` | 10 × 10 | `in` (-5, 0), `out` (5, 0) |
| `delay()` | 11 × 4 | `in` (-5.5, 0), `out` (5.5, 0) |
| `cloud()` | 11 × 12 | `in` (-5.3, 0), `out` (4.1, 0) |

## Text and theme

`txt(text, size:, weight:, color:)` is the only way to make text inside custom drawings.
`title-size`, `small-size`, `heading-size`, `ink(dom)`, `tint(dom)`, `accent(dom)` and
`pen(width-name, color:)` give theme values for custom symbols; `make(w, h, ports, body, ...)`
builds a new symbol, see `rtl.typ`.

## Lint findings

| Finding | Fix |
|---|---|
| `slanted wire`, `off-grid wire` | Route with `hv`/`hvh` or move the port onto the grid. |
| `wire ... through <id>` | Reroute around the symbol. |
| `wire ... through text`, `text ... on symbol`, `texts overlap`, `text on a region border` | Move the note. |
| `junction without dot at` | Add `dot(pt)`, or end the wire elsewhere. |
| `wires overlap` | Two wires share a segment: separate them or merge them with a dot. |
| `symbols overlap` | Move one. |
| `<id>: text ... exceeds` | The title does not fit: widen the symbol or shorten the text. |
