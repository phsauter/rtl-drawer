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
   level of detail of each part. Read the RTL for the real names. Sketch the columns and rows
   along the data flow (below), one region per clock domain, the ports on the outer edges.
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
5. **Fix every lint finding, then look at the PNG** (with your image reader) and fix what the
   lint cannot see: crossings that could be avoided, labels far from their wire, cramped or
   empty areas, wrong names. Repeat from step 4. A figure is done with 0 findings and after a
   look.
6. Give the user the PNG path, and the SVG for editing.

## Drawing rules

- **Grid:** one unit is 3 pt (the 8 px step of the template). Put wires and ports on integer
  coordinates; the lint reports off-grid wires. `y` grows upwards.
- **Colour means clock domain.** Pass `dom:` to symbols with state (`reg`, `sync`, `ff`, `ram`,
  `headed`, `fsm`, `cdc-fifo`) and to `region`. Their control heads and FSM corners take the
  domain colour. Control and data wires are black; colour a wire only when it carries a clock.
  The built-in domains are `sys` (grey), `tx` (blue), `rx` (green), `analog` (orange) and
  `scan` (purple); add or rename domains under `[domain]` in a `theme.toml` (below).
- **Colour by function** where colour does not mean clock domain, as in a block diagram of a
  system in one clock: `block(..., kind: ...)` fills the block by the PULP colour sheet:
  `core` red, `memory` blue, `interconnect` green, `accelerator` orange, `peripheral` purple,
  `background` grey. Do not mix the two meanings: with several clock-domain regions, leave
  blocks white; a single region around everything is fine.
- **Clocks are implied by the region.** Draw clock wires only where the clock is the point:
  clock gates, dividers, clock muxes. Registers, synchronizers, RAMs and CDC FIFOs keep their
  clock notch.
- **Synchronizers** sit just behind the boundary their input crosses, on the target side, facing
  away from it. A CDC FIFO straddles the boundary.
- **Data flows in one direction:** left to right, or top to bottom, or both (requests left to
  right, memory top to bottom). Order the columns or rows by that flow: sources and managers
  first, then interconnect, then targets and memory. Return paths (responses, RX) run the
  other way on their own row or column, not back through the middle.
- **Ports of the figure are pulled out to the containing rectangle** (the region around
  everything): every port is a wire that crosses its edge and ends in a `flag` just outside,
  never a flag floating inside. All flags of one edge line up in one column (left, right) or
  row (top, bottom), grouped by interface; inputs on the left or top, outputs on the right or
  bottom, as far as the data flow allows. The flag text runs on from the wire end, so leave
  room outside.
- **Regions are clock domains; module boundaries are `region(..., dom: none)`**: a black dashed
  outline without fill, drawn after the domain regions so the domain shows through, and
  nested as deep as the hierarchy you show. A figure of one module is that module; its ports
  are the flags. `span` names columns above the figure. Blocks in a domain other than the
  surrounding one go into a region of their own, however small.
- **Optional parts** (present by a configuration parameter) are `block(..., optional: true)`,
  with the parameter in `sub`, and the legend explains the dashed outline.
- **Block diagrams:** keep blocks of one kind the same size and in one column or row, put
  buses on a backbone (crossbar, demux) drawn as a tall block with ports along its side, and
  put notes and the legend in a free corner, not scattered. Size a block by its role, not by
  its port count: a pass-through stage (cut, shim, filter) is narrow, however many buses it
  carries. Make the figure no larger than its content; large empty areas mean rearrange.
- **Width marks** (`width`) only on plain data buses, not on bundles of unrelated signals. Draw
  buses with `kind: "bus"`.
- **Every mux input shows its select value**; `mux(n, values: (...))` names them.
- **Every T-junction gets a `dot`.** Crossings without a dot are not connected; keep them few.
- **Labels:** put a `note` on a free segment of its wire, `anchor: "south"` for horizontal
  wires. Use the names of the RTL. A leading `~` draws an overline (active low).
- **Detail per level:** abstract layers as `block`s with a `pattern` icon; structures as
  `headed`, `fsm`, `cdc-fifo`, `funnel`; cells as `reg`, `mux`, `gate`, `buf`. One figure can go
  abstract, cells, structures, abstract along the data path.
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
- Gate and mux sizes put their ports on the grid only if the symbol centre is on the grid; place
  inverters (`buf(inv: true)`) by a port: `put(id, buf(inv: true), at: p, anchor: "in")`.
- Colours mix in RGB because Inkscape draws `oklab()` black; `rtlfig` warns if any slip through.

## Files

- `bin/rtlfig`: renders and lints; `--theme`, `--out`, `--root`; `DPI` sets the PNG resolution.
- `bin/svg.py`: rebuilds Typst's SVG with named groups and real text (called by `rtlfig`).
- `packages/local/rtlfig/0.1.0/rtl.typ`: the library; `references/api.md` lists its functions.
- `examples/*`: figures with their renders; `tests/run.sh` renders all of them.
