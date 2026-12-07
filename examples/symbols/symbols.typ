#import "@local/rtlfig:0.1.0": *

// Every symbol in all directions it supports, with stubs on its ports
#let io(y) = (("in", "west", y), ("out", "east", y))
#let rows = (
  (("buf", buf()), ("inverter", buf(inv: true)), ("gate &", gate("&")),
   ("gate ≥1, 3 in, inv", gate("≥1", n: 3, inv: true)), ("clock-gate", clock-gate(dom: "tx")),
   ("mux 2", mux(2)), ("mux 3", mux(3)), ("mux 4", mux(4)), ("demux 2", demux(2))),
  (("reg", reg(dom: "tx")), ("reg small", reg(small: true, dom: "rx")), ("sync", sync(dom: "tx")),
   ("sync reset", sync(dom: "rx", reset: true)), ("ff", ff(dom: "tx")),
   ("ff set", ff(preset: true)),
   ("latch", ff(latch: true)), ("ram dual", ram(dom: "sys")), ("ram single", ram(dual: false))),
  (("fsm", fsm(10, 10, dom: "tx", ports: (("in", "west", 5), ("out", "east", 5)))),
   ("fifo", fifo()), ("lifo", fifo(lifo: true)), ("array dual", array()),
   ("array single", array(dual: false)), ("rom", rom), ("iec-ram", iec-ram("16 × 32b", 16)), ("iec-rom", iec-rom("8 × 32b", 8)), ("iec-fifo", iec-fifo("8 × 32b", 8)), ("cdc-fifo", cdc-fifo("data", src: "tx", dst: "sys")),
   ("lut", lut), ("cloud", cloud())),
  (("adder", adder()), ("adder small", adder(small: true)), ("alu", alu("ALU", op: true)),
   ("compare", compare("≥")), ("multiplier", multiplier), ("increment", increment()),
   ("shift left", shift(-1)), ("shift right", shift(1)), ("shifter", shifter(n: 2))),
  (("half adder", bit-adder()), ("full adder", bit-adder(full: true)), ("node", node("+")),
   ("delay", delay()),
   ("block", block(title: "block", sub: "subtitle",
     ports: (("in", "west", 7), ("out", "east", 7)))),
   ("block with clock", block(title: "block", ports: (("clk", "north", 8),), clocks: ("clk",))),
   ("optional, kind", block(title: "block", sub: "Cfg.Dma", optional: true,
     kind: "accelerator")),
   ("headed", headed("title", slots(), sub: "subtitle", dom: "scan")),
   ("scan-chain", scan-chain("chain", n: 4, dom: "scan", ports: (("clk", "east", 3),),
     clocks: ("clk",))), ("reg-file", reg-file("regs", dom: "sys")),
   ("interface", interface(14, 22, "bus", (("in", "west", ("AR",)),
     ("out", "east", ("R",)))))),
  (("funnel", funnel("8:1", w: 14, h: 20, lanes: 8, ports: io(10))),
   ("funnel split", funnel("1:4", lanes: 4, split: true, ports: io(8))),
   ("funnel, names", funnel("pack", lanes: ("AW", "W", "AR", "R", "B"), ports: io(8)))),
)

// Patterns that need the body of headed(), and ones that also fit block() and fsm()
#let patterns = (
  ("slots()", slots(), 8), ("queues(..)", queues("AW", "W", "AR", "R", "B"), 12),
  ("ring(..)", ring("rd", "wr"), 8), ("entries(..)", entries("v", "tag", "data"), 10),
  ("chain()", chain(), 8), ("steps()", steps(), 8), ("steps(limit)", steps(limit: true), 8),
  ("counter()", counter(), 8), ("xbar()", xbar(), 8), ("arbiter()", arbiter(), 8),
  ("split", split, 8), ("realign", realign, 8), ("words()", words(), 8), ("bridge", bridge, 8),
)
#let icons = (
  ("frame()", frame()), ("frame(check)", frame(check: true)),
  ("fields(..)", fields("hdr", "data", "crc", added: (0,), removed: (2,))),
  ("bits(..)", bits("00001111")), ("window()", window()), ("drop", drop),
  ("clock-wave", clock-wave), ("pll-loop", pll-loop), ("chain()", chain(n: 3)),
  ("counter()", counter()), ("counter(down)", counter(up: false)), ("xbar()", xbar()),
  ("arbiter()", arbiter()), ("split", split), ("realign", realign), ("bridge", bridge),
  ("fan()", fan()), ("fan(merge)", fan(merge: true)), ("cut", cut), ("words()", words()), ("storage()", storage()), ("storage(fixed)", storage(fixed: true)),
  ("connector()", connector()), ("usb", usb),
)

#schematic({
  for (r, row) in rows.enumerate() {
    for (c, (name, s)) in row.enumerate() {
      let (x, y) = (c * 60, -r * 64)
      note((x, y + 15), name, size: 7pt, weight: "bold")
      for (d, dx, dy) in (("east", -14, 0), ("west", 14, 0),
                          ("south", -14, -28), ("north", 14, -28)) {
        if s.upright and d in ("north", "south") { continue }
        let id = "s" + str(r) + "-" + str(c) + d
        for (n, p) in s.ports {
          let (nx, ny) = normal.at(side-of(d, p.at(2)))
          let (px, py) = rot(d, p.slice(0, 2))
          draw.line((x + dx + px, y + dy + py), (rel: (2 * nx, 2 * ny)), stroke: pen("wire"))
        }
        put(id, s, at: (x + dx, y + dy), dir: d)
      }
    }
  }
  for (i, (name, pattern, body)) in patterns.enumerate() {
    let x = 180 + 24 * i
    note((x, -302), name, size: 7pt, weight: "bold")
    put("headed" + str(i), headed("headed", pattern, body: body, dom: "sys"),
      at: (x, -305), anchor: "north")
  }
  for (i, (name, pattern)) in icons.enumerate() {
    let x = 180 + 24 * i
    note((x, -332), name, size: 7pt, weight: "bold")
    put("block" + str(i), block(title: "block", pattern: pattern), at: (x, -344))
    put("fsm" + str(i), fsm(18, 14, title: "fsm", pattern: pattern, dom: "tx"), at: (x, -362))
  }
})
