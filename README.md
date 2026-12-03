# rtl-figures

Schematics and block diagrams of digital hardware, written as Typst source and rendered to an
SVG with named groups and real text (editable in Inkscape), a PDF and a PNG. One library covers
every level of detail: cells (registers, synchronizers, gates, muxes), structures (FSMs, FIFOs,
CDC FIFOs, register files, serializers) and abstract blocks. A lint reports slanted or
overlapping wires, missing junction dots and overlapping text.

![config apply](examples/config-apply/apply.png)

## Install

Needs bash, curl, tar with xz and python3 ≥ 3.6 on Linux or macOS. Inkscape is optional; with it,
the PNG is rendered from the editable SVG.

```sh
./install.sh                       # Typst 0.15.1 and CeTZ into .tools/
./install.sh --skill ~/.claude/skills   # also link the repo as an agent skill
```

## Use

```sh
bin/rtlfig docs/fig/datapath.typ   # writes datapath.svg, .pdf and .png next to it
```

A figure imports the library and places symbols in one `schematic`:

```typst
#import "@local/rtlfig:0.1.0": *

#schematic({
  region((0, 0), (40, 30), "system clock", dom: "sys")
  put("r", reg(dom: "sys"), at: (16, 12), anchor: "d")
  wire((4, 12), "r.d", kind: "bus")
  wire("r.q", (36, 12), kind: "bus")
})
```

`bin/rtlfig` exits with 1 if the lint finds anything, and 2 if rendering fails. `DPI` sets the
PNG resolution.

- [SKILL.md](SKILL.md): workflow and drawing rules, written for agents.
- [references/api.md](references/api.md): every function and its ports.
- [examples/symbols/symbols.png](examples/symbols/symbols.png): every symbol.

## Theme

Colours, sizes and line widths are in `packages/local/rtlfig/0.1.0/theme.toml`. A `theme.toml`
next to a figure, or `--theme file.toml`, changes some of them; colour means clock domain, and
new domains go under `[domain]`. [examples/dark-theme](examples/dark-theme) is a dark theme.

## Layout

| Path | Content |
|---|---|
| `bin/rtlfig` | Renders and lints a figure. |
| `bin/svg.py` | Rebuilds Typst's SVG with named groups, Inkscape layers and text. |
| `packages/local/rtlfig/0.1.0/` | The Typst package: `rtl.typ` and `theme.toml`. |
| `examples/` | Figures with their renders. |
| `tests/run.sh` | Renders every example; fails on any lint finding. |
| `install.sh` | Installs Typst and CeTZ into `.tools/`. |

## License

Apache 2.0, see [LICENSE](LICENSE).
