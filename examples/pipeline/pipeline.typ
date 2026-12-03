#import "@local/rtlfig:0.1.0": *

// Invented pipeline to judge the colours of many registers
#let stages = range(5)
#let rows = ((0, "tx"), (-18, "tx"), (-40, "rx"), (-58, "rx"), (-80, "sys"))
#let r(i, s) = "r" + str(i) + "-" + str(s)

#schematic({
  for s in stages {
    let x = 36 * s
    for (i, (y, dom)) in rows.enumerate() {
      put(r(i, s), reg(dom: dom), at: (x, y), anchor: "d")
      wire((x - 4, y + 7), (x, y + 7))
      dot((x - 4, y + 7))
    }
    // Each clock has its own enables
    for (dom, y0, y1) in (("tx", 14, -11), ("rx", -27, -51), ("sys", -67, -73)) {
      wire((x - 4, y0), (x - 4, y1), arrow: false)
      note((x - 4, y0), "en_" + dom, anchor: "south")
    }
    if s == 0 {
      for (i, (y, _)) in rows.enumerate() { wire((x - 12, y), r(i, s) + ".d", kind: "bus") }
      continue
    }
    let from = x - 31
    let p(i) = r(i, s - 1) + ".q"
    put("alu" + str(s), alu("ALU"), at: (from + 13, -9))
    wire(..hvh(p(0), "alu" + str(s) + ".a", x: from + 5), kind: "bus")
    dot((from + 5, -18))
    wire((from + 5, -18), (from + 5, -13), "alu" + str(s) + ".b", kind: "bus")
    wire(..hvh("alu" + str(s) + ".out", r(0, s) + ".d", x: from + 21), kind: "bus")
    wire(p(1), r(1, s) + ".d", kind: "bus")

    put("mux" + str(s), mux(2), at: (from + 13, -42))
    wire(p(2), "mux" + str(s) + ".in0", kind: "bus")
    dot((from + 5, -58))
    wire((from + 5, -58), (from + 5, -44), "mux" + str(s) + ".in1", kind: "bus")
    wire(..hvh("mux" + str(s) + ".out", r(2, s) + ".d", x: from + 21), kind: "bus")
    wire((from + 13, -53), "mux" + str(s) + ".sel")
    note((from + 13, -53), "sel", anchor: "west")
    wire(p(3), r(3, s) + ".d", kind: "bus")

    put("inc" + str(s), increment(), at: (from + 14, -80))
    wire(p(4), "inc" + str(s) + ".in", kind: "bus")
    wire("inc" + str(s) + ".out", r(4, s) + ".d", kind: "bus")
  }
  for (x, dom) in ((0, "tx"), (36, "rx")) {
    put("sync" + dom, sync(dom: dom), at: (x, -100), anchor: "d", name: "sync")
    wire((x - 12, -100), "sync" + dom + ".d")
  }
  legend((90, -93), (("sig", "tx", "TX clock"), ("sig", "rx", "RX clock"),
    ("sig", "sys", "system clock")))
})
