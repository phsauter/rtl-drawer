---
name: rtl-figures
description: Draw RTL documentation figures, from cell-level schematics to block diagrams, as Typst source rendered to an editable SVG, a PDF and a PNG, with a symbol library (registers, synchronizers, CDC FIFOs, muxes, gates, FSMs, buffers, arithmetic) and a lint for wiring and overlaps. Use when asked to draw, update or review a schematic, block diagram or datapath figure of hardware. Not for timing diagrams or plots.
---

# RTL figures

A figure is a Typst file that places symbols from the `rtlfig` library on a grid and connects
them with rectilinear wires. `bin/rtlfig` renders it and lints it. The output SVG has named,
nested groups and real text, so people can edit it in Inkscape.

This file's folder is the repo root; below, `$RTLFIG` stands for it.

## Setup

Run `$RTLFIG/install.sh` once if `$RTLFIG/.tools/typst/typst` is missing. It downloads Typst
0.15.1 and the CeTZ package and renders an example. It needs network access to `github.com`,
`objects.githubusercontent.com` and `packages.typst.org`.

## Workflow

1. **Plan before drawing.** List the blocks, the signals between them, the clock domains and the
   level of detail of each part. Read the RTL for the real names. Name the main data path
   (the one the figure is about) and the stages along it; that path gets the centre of the
   figure. Sketch the columns and rows along the data flow (below), one region per clock
   domain, the ports on the edges of the regions they belong to.
2. **Start from an example** in `$RTLFIG/examples`: `pipeline/pipeline.typ` (a few cells,
   the smallest), `config-apply/apply.typ` (control and a CDC handshake) or
   `alink-interface/interface.typ` (a full interface at several levels of detail).
   The symbol sheet `examples/symbols/symbols.png` shows every symbol in every direction.
3. **Write the figure** in the user's repo, for example `docs/fig/name.typ`, starting with
   `#import "@local/rtlfig:0.1.0": *` and one `#schematic({ ... })`. Keep the coordinates of
   rows and columns in named variables at the top.
4. **Render:** `$RTLFIG/bin/rtlfig docs/fig/name.typ`. It writes `name.svg`, `name.pdf` and
   `name.png` next to the source and prints the lint findings. Exit 1 means findings, 2 a
   failure.
5. **Fix every lint finding, then look at the PNG** (with your image reader; crop areas with
   PIL to see details) and fix what the lint cannot see. Check, in this order:
   - Can you point at the main data path and follow it in one direction? Is it central?
   - Does any wire cross a symbol, detour, jog or run much longer than the distance between
     its ends? Move the symbols, not the wire. Does a wire between two blocks leave and enter
     both near their middle?
   - Are like parts in one aligned column or row, and are blocks and tables no larger than
     their content (compare row heights of tables, sizes of blocks of one kind)?
   - Does every icon say something the name does not? Is colour and dashing used as below?
   - Do all flags sit on a region edge next to what they connect to, and are there arrows
     only where needed?
   - Does every block show its name, and every storage its size?
   Repeat from step 4. A figure is done with 0 findings and after a look.
6. Give the user the PNG path, and the SVG for editing.

## Drawing rules

- **Grid:** one unit is 3 pt (the 8 px step of the template). Put wires and ports on integer
  coordinates; the lint reports off-grid wires. `y` grows upwards.
- **Region colour means clock domain.** Pass `dom:` to symbols with state (`reg`, `sync`, `ff`, `ram`,
  `headed`, `fsm`, `cdc-fifo`) and to `region`. Their control heads and FSM corners take the
  domain colour. Control and data wires are black; colour a wire only when it carries a clock.
  The built-in domains are `sys` (grey), `tx` (blue), `rx` (green), `analog` (orange) and
  `scan` (purple); add or rename domains under `[domain]` in a `theme.toml` (below).
- **Colour by function in system diagrams, sparingly inside modules.** The PULP colour sheet
  gives each kind a meaning: `core` red for compute (cores), `interconnect` green, `memory`
  blue for storage, memories and caches, `peripheral` purple, `accelerator` orange,
  `background` grey. In a system block diagram whose blocks are whole modules, give every
  module its kind (`block(..., kind: ...)`). Inside a module, black and white is the default:
  colour only the few parts a reader should find first. With clock-domain regions, the domain
  colour stays on the regions, control heads and FSM corners.
- **Clocks are implied by the region.** Draw clock wires only where the clock is the point:
  clock gates, dividers, clock muxes. Registers, synchronizers, RAMs and CDC FIFOs keep their
  clock notch.
- **Synchronizers** sit just behind the boundary their input crosses, on the target side, facing
  away from it. A CDC FIFO straddles the boundary.
- **Data flows in one direction:** left to right, or top to bottom, or both (requests left to
  right, memory top to bottom). Order the columns or rows by that flow: sources and managers
  first, then interconnect, then targets and memory. Return paths (responses, RX) run the
  other way on their own row or column, not back through the middle.
- **Ports sit on the boundary they belong to.** A `flag` marks a port of a module or of the
  figure and is placed exactly on that region's edge (the lint checks it), never floating
  inside or outside. The wire runs from inside up to the edge without an arrow: the flag
  itself shows the direction. All flags of one edge line up, grouped by interface; inputs on
  the left or top, outputs on the right or bottom, as far as the data flow allows. The flag
  text runs on outside, so leave room there. A flag sits opposite the part it connects to;
  do not spread flags evenly along an edge, and leave out ports that connect to nothing
  drawn (clock, reset, test mode). Only real ports get flags: an internal link is a
  wire (a trunk with junction dots if it fans out), never a pair of labelled stubs or a flag.
- **Few arrows.** Wires have no arrowhead by default; the data flow direction (left to right,
  top to bottom) carries the meaning. Use `arrow: true` only where the direction is not
  obvious: feedback and wires against the flow, a control input entering a block from the
  side, a handshake between two blocks of one stage.
- **Regions are clock domains; module boundaries are `region(..., dom: none)`**: a black dashed
  outline without fill, drawn after the domain regions so the domain shows through, and
  nested as deep as the hierarchy you show. A figure of one module is that module; its ports
  are the flags. `span` names columns above the figure. Blocks in a domain other than the
  surrounding one go into a region of their own, however small.
- **Optional parts:** draw the default configuration solid. Dash (`block(..., optional: true)`,
  parameter in `sub`) only what the default leaves out but the figure should show; if most
  blocks would be dashed, the dashing means nothing. The legend explains the dashed outline.
- **Block diagrams:** keep blocks of one kind the same size and in one column or row, put
  buses on a backbone (crossbar, demux) drawn as a tall block with ports along its side, and
  put notes and the legend in a free corner, not scattered. Size a block by its role, not by
  its port count: a pass-through stage (cut, shim, filter) is narrow, however many buses it
  carries. A block is as large as its title, icon and ports need, no larger; an empty block
  makes the text look small. Every block shows its name (the lint reports a block without
  a title); a narrow block such as a cut still needs room for it. Keep at least 3 units
  between blocks (the lint checks it). Make the figure no larger than its content; large empty areas
  mean rearrange.
- **Three wire weights:** `kind: "bus"` (thick) for wide data links such as AXI channels, data
  words and bundles of buses; `kind: "vec"` (medium) for other multi-bit signals such as
  addresses, counters, config fields and select values; the default `kind: "sig"` (thin) for
  single-bit control. Width marks (`width`) only on plain data buses and vectors, on a free
  segment, not on bundles of unrelated signals.
- **Every mux input shows its select value**; `mux(n, values: (...))` names them and widens
  the mux to fit. Write constants as SystemVerilog literals (`const(p, "'0")`, `8'hAA`) so
  they do not read as select values.
- **Every T-junction gets a `dot`.** Crossings without a dot are not connected; keep them few,
  and never route a wire with extra corners or jogs just to reach a port: move the symbol
  so the wire is straight or has one bend. Two blocks joined by one wire are centred on
  each other, so the wire runs straight and meets both in the middle. A wire never passes through a symbol, and a
  block sits next to what it drives, so the wire between them is short.
- **Labels:** put a `note` on a free segment of its wire, `anchor: "south"` for horizontal
  wires. Use the names of the RTL. A leading `~` draws an overline (active low).
- **Icons only where they explain, and then the standard symbol.** A block whose name says
  what it is (`uart`, `gpio`, `i2c`, `clint`, a debug module) gets no icon; a made-up or
  unclear icon (steps, odd counters, lines for storage) is worse than none. In a block, use
  the standard pattern: `xbar` for a crossbar, `fan()` for a demux (`fan(merge: true)` for a
  mux), `cut` for a pipeline cut, `storage()` for a memory, cache or buffer
  (`storage(fixed: true)` for a ROM), `connector()` for a
  pin interface, `usb` for USB, `bits("RV64")` for a RISC-V core.
  The icon sits centred below the title and grows with large blocks.
- **Storage as storage symbols** inside a module: `rom` for a ROM (contents fixed at design
  time), `array()` for a small addressed buffer filled at run time (program buffer, data
  registers); both have the address decoder on their `adr` side, so wire the address or
  select into `adr`. Note the size of every storage in its name (`progbuf, 8 x 32b`,
  `debug ROM, 2 KiB`, `depth 16`), with b for bits and B for bytes. Use `ram` for an SRAM macro,
  `fifo` for a queue or buffer, `headed` with `entries` for a register file whose fields
  matter (rows about 3 units high; one table's rows as high as another's), `reg` for a
  single register. Draw the real structures the RTL has (`fsm` with its states, `cdc-fifo`,
  `funnel`, counters as `reg` + `increment`) rather than labelled boxes. A pattern is a
  function `(P, w, h) => { ... }` that draws with `draw.*` at `P((x, y))` in a w × h area
  around (0, 0); write one only for a structure no symbol shows.
- **Detail per level:** abstract layers as `block`s; structures as
  `headed`, `fsm`, `cdc-fifo`, `funnel`; cells as `reg`, `mux`, `gate`, `buf`. One figure can go
  abstract, cells, structures, abstract along the data path. Parts beside the subject (a
  register interface, a config block) are one `block` with a short `sub`, not a table of
  their fields.
- **System diagrams** read left to right: one aligned column of bus managers (cores and DMA
  first, then the other managers), the crossbar as a large central block with one port per
  link, then the subordinates (memory chain, external ports, the bridge chain to the
  peripheral bus). The peripheral bus demux is also a large block near the crossbar with
  one line per peripheral, not a shared trunk. Peripherals go in a row along the bottom with
  their pins on the bottom edge; interrupt controllers sit next to the core. A link from the
  crossbar back to a manager's subordinate port runs beside its manager bus, with an arrow.
- **Module diagrams:** the main data path is the central axis (for a debug module the DMI
  request and response, for a DMA the read-buffer-write path); control (FSMs, config) sits
  above or below the stage it controls; clock-domain regions span the full height so the
  path crosses them straight.
- **Stages:** even within one module or clock domain, sort the parts into stages of the data
  flow (for example decode, queue, issue, transfer, response) and align each stage in one
  column or row. Keep like parts together: all managers in one column, all peripherals in
  one column, all FIFOs of a path in one row.
- **Size:** a figure must fit a page with readable text: at most 480 × 300 units (the lint
  reports larger ones). When a module needs more detail than that, split it: an overview
  figure with the stages as blocks, and one detail figure per stage, each with its own ports.
- **Text:** block names are the largest text inside the figure; keep `sub` text to a short
  line or two. Make blocks big enough for their names rather than shrinking text.
- **Group** related parts with `section("name", { ... })`; the outermost sections become
  Inkscape layers.

## Theme

`packages/local/rtlfig/0.1.0/theme.toml` holds every colour, size and line width. To change
some of them for one figure, put only those values in a `theme.toml` next to it, or pass
`--theme file.toml`. `examples/dark-theme/theme.toml` is a complete dark theme.

## Gotchas

- **Wire points:** consecutive points must share x or y; a wire never routes itself. Use
  `hv`, `vh` and `hvh` between points that differ in both. One slanted wire also causes
  "through" and "junction" findings: fix slanted wires first.
- **Junctions:** a wire end that touches another wire anywhere but at its end needs a `dot`.
  Plain crossings need none.
- **Region titles** take the top-left corner of the region (about 3 units high, plus the
  `sub`); keep wires and symbols out of it.
- **A single port** needs a trailing comma: `ports: (("ok", "south", 6),)`.
- **"Unknown element 'x'"** means a wire refers to symbol `x` before its `put`.
- `in` and `set` are keywords; do not use them as names. Port names in strings are fine:
  `"in"`, but write `("in"): ...` for dictionary keys.
- A top-level `else` on a new line is silently dropped: keep `} else {` on one line.
- Do not shadow built-ins such as `sym`, `label`, `table`, `color`, `text`.
- CeTZ names cannot contain `.`; use `-` (`"s-th"`).
- **A wire can only reach anchors of symbols placed earlier in the file.** Place all symbols of
  a section first, then draw its wires.
- `(a, "-|", b)` is the point (b.x, a.y), and `(a, "|-", b)` is (a.x, b.y).
- All text must go through `note`, `txt` or symbol titles; other Typst text breaks the SVG
  rebuild.
- Gate and mux sizes put their ports on the grid only if the symbol centre is on the grid (a
  mux is 4, 6, 8... wide with its values; read its ports from `references/api.md` or place it
  by anchor); place
  inverters (`buf(inv: true)`) by a port: `put(id, buf(inv: true), at: p, anchor: "in")`.
- Colours mix in RGB because Inkscape draws `oklab()` black; `rtlfig` warns if any slip through.

## Files

- `bin/rtlfig`: renders and lints; `--theme`, `--out`, `--root`; `DPI` sets the PNG resolution.
- `bin/svg.py`: rebuilds Typst's SVG with named groups and real text (called by `rtlfig`).
- `packages/local/rtlfig/0.1.0/rtl.typ`: the library; `references/api.md` lists its functions.
- `examples/*`: figures with their renders; `tests/run.sh` renders all of them.
