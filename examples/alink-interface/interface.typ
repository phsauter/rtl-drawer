#import "@local/rtlfig:0.1.0": *

// Rows of the macro pins and of the CDC FIFO ports
#let (y-pll, y-en, y-txd, y-txc, y-rxd, y-rxc) = (152, 142, 112, 90, 62, 36)
#let (y-token, y-tx, y-rx) = (126, 106, 55)
#let (y-sck, y-sdi, y-sdo) = (-5, -10, -18)   // scan clock, inputs and output
#let xe = 92    // macro edge
#let xp = 100   // left edge of the PHY clock domains
#let xc = 222   // PHY clocks to clk_i
#let (x1, x2, x3, x4) = (272, 298, 324, 347)   // link layer and AXI
#let channels = ("AW", "W", "AR", "R", "B")

#schematic({
  section("regions", {
    region((8, -26), (xe, 170), "alink_macro", dom: "analog",
      sub: "VDD_ALINK: separate net, tied to the core VDD on the PCB")
    region((xp, 86), (xc - 1, 170), "TX PHY clock", dom: "tx", sub: "TXCLKOUTN", clk: y-txc)
    region((xp, 0), (xc - 1, 82), "RX PHY clock", dom: "rx", sub: "RXCLKOUT", clk: y-rxc)
    region((xc + 1, -26), (360, 170), "system clock", dom: "sys", sub: "clk_i")
  })

  section("layers", {
    span(8, xe, 184, "analog PHY", color: "analog")
    span(xp, 165, 184, "alink_phy_ctrl")
    span(168, 254, 184, "alink_cdc")
    span(258, 334, 184, "data link layer")
    span(338, 360, 184, "AXI")
  })

  section("alink_macro", {
    section("serializers", {
      put("pll", block(title: "PLL", pattern: clock-wave, ports: (("ref", "west", 7),
        ("rdy", "east", 7),
        ("clk", "south", 8))), at: (30, y-pll))
      // Forwards the clock only while the TX enables it; the word clock keeps running
      put("cg", clock-gate(dom: "analog"), at: (18, 132), dir: "west")
      put("ser", funnel("8:1", w: 14, h: 20, lanes: 8, ports: (("d", "west", 10),
        ("tx", "east", 10),
        ("clk", "north", 7), ("div", "south", 7))), at: (30, y-txd), dir: "west")
      put("div", block(10, 8, title: "÷8", ports: (("in", "north", 5), ("out", "east", 4)),
        clocks: ("in",)), at: (30, y-txc))
      put("des", funnel("1:8", w: 14, h: 20, lanes: 8, ports: (("q", "west", 10),
        ("rx", "east", 10),
        ("ck", "south", 4), ("cin", "south", 10))), at: (30, y-rxd), dir: "west")

      wire("pll.clk", "ser.clk", color: "analog")
      dot((30, 132), color: "analog")
      wire((30, 132), "cg.clk", color: "analog")
      wire("ser.div", "div.in", color: "analog")
      wire((8, y-pll), "pll.ref", color: "analog")
      wire("cg.out", (8, 132), color: "analog")
      wire("ser.tx", (8, y-txd))
      wire((8, y-rxd), "des.rx")
      wire(..hv((8, 46), "des.cin"), color: "analog")
      for (y, n, kind) in ((y-pll, "clk_ref", "in"), (132, "clk_fwd_out", "out"),
                           (y-txd, "tx", "out"),
                           (y-rxd, "rx", "in"), (46, "clk_fwd_in", "in")) {
        flag((8, y), n, kind: kind)
      }
    })
    // Word clocks: the scan chain selects the polarity, CKBUFX4 drives the pin
    for (p, y, net, dom) in (("tx", y-txc, "CLKDIV8", "tx"), ("rx", y-rxc, "DEMUXCLK", "rx")) {
      section(net, {
        put(p + "b", buf(), at: (53, y + 5), name: "CKBUFX1", name-at: "north")
        put(p + "i", buf(inv: true), at: (53, y - 5), name: "CKINVX1")
        put(p + "m", mux(2), at: (64, y))
        put(p + "o", buf(), at: (74, y), name: "CKBUFX4")
        dot((47, y), color: dom)
        wire(..vh((47, y), p + "b.in"), color: dom)
        wire(..vh((47, y), p + "i.in"), color: dom)
        wire(..hvh(p + "b.out", p + "m.in0", x: 59), color: dom)
        wire(..hvh(p + "i.out", p + "m.in1", x: 59), color: dom)
        wire(p + "m.out", p + "o.in", color: dom)
        wire(p + "o.out", (xp, y), color: dom, arrow: false)
        if p == "tx" { note((35, y), net, anchor: "south-west", color: dom) } else { note((31, y + 4), net, anchor: "east", color: dom) }
      })
    }
    wire("div.out", (47, y-txc), color: "tx", arrow: false)
    wire(..vh("des.ck", (47, y-rxc)), color: "rx", arrow: false)

    section("data repeaters", {
      // One repeater per data bit
      put("txd", buf(), at: (53, y-txd), dir: "west", name: "CKBUFX4 ×8", name-at: "north")
      put("rxd", buf(), at: (53, y-rxd), name: "CKBUFX4 ×8", name-at: "north")
      wire("txd.out", "ser.d", kind: "bus")
      wire("des.q", "rxd.in", kind: "bus")
      width((41, y-txd), 8)
      width((41, y-rxd), 8)
    })

    section("scan chain", {
      put("chain", scan-chain("PHY scan chain", sub: "configuration", w: 40, body: 10,
        dom: "scan", clocks: ("clk",), ports: (("clk", "east", 3), ("i", "east", 8),
        ("o", "east", 16), ("tx", "north", 20), ("rx", "north", 39))),
        at: (65, y-sck), anchor: "clk")
      wire("chain.rx", "rxm.sel", arrow: true)
      wire("chain.tx", (45, 74), (64, 74), "txm.sel", arrow: true)
      note((65, 16), "CLKEDGESELRX", anchor: "west")
      note((63, 74), "CLKEDGESELTX", anchor: "south-east")
    })
  })

  section("CDC FIFOs", {
    put("ftok", cdc-fifo("TX token", src: "sys", dst: "tx"), at: (xc + 9, y-token), anchor: "in",
      dir: "west")
    put("ftx", cdc-fifo("TX data", src: "sys", dst: "tx", ports: (("rdy", "east", 3),)),
      at: (xc + 9, y-tx), anchor: "in", dir: "west")
    put("frx", cdc-fifo("RX data", src: "rx", dst: "sys"), at: (xc - 9, y-rx), anchor: "in")
  })

  section("TX PHY clock", {
    put("fsm", fsm(24, 28, title: "TX FSM", sub: ("warm-up", "sync", "idle", "run"), dom: "tx",
      ports: (("pll", "west", 4), ("en", "west", 14), ("state", "west", 23),
        ("hold", "east", 4), ("hso", "east", 9), ("hsi", "east", 14),
        ("rt", "south", 8), ("valid", "south", 14), ("ready", "south", 20))), at: (146, 142))
    // Synchronizers are just behind the boundary that their input crosses
    put("syp", sync(dom: "tx"), at: (xp + 3, y-pll), anchor: "d", name: "sync", name-at: "north")
    put("syh", sync(dom: "tx"), at: (xc - 4, y-pll), anchor: "d", dir: "west", name: "sync",
      name-at: "north")
    put("syt", sync(dom: "tx"), at: (198, 167), anchor: "d", dir: "south", name: "sync",
      name-at: "east")
    put("txm", mux(4, values: ("W", "S", "–", "R"), sel: "north"), at: (114, y-txd), dir: "west")
    put("start", fsm(22, 14, title: "frame start", sub: "token, gap", dom: "tx", ports: (
      ("ready", "west", 4), ("valid", "west", 10), ("token", "east", 4), ("last", "south", 5),
      ("pop", "south", 13))), at: (190, 123))

    wire("pll.rdy", "syp.d")
    wire("syp.q", "fsm.pll")
    wire("syh.q", "fsm.hold")
    wire((xc - 1, y-pll), "syh.d")
    flag((xc - 1, y-pll), "hold_i", side: "east")
    wire(..vh("syt.q", "fsm.hsi"))
    wire((198, 170), "syt.d")
    flag((198, 170), "training_handshake_i", side: "north")
    wire("fsm.hso", (170, 147), (170, 170))
    flag((170, 170), "training_handshake_o", side: "north", kind: "out")

    wire(..hv("fsm.en", "cg.en"), arrow: true)
    wire(..hv("fsm.state", "txm.sel"), kind: "vec", arrow: true)
    note((124, 133), "state", anchor: "south")
    wire("txm.out", "txd.in", kind: "bus")
    for (i, v) in ("8'hAA Tx_Warmup", "8'hFF Tx_Synch2", "8'h00 otherwise").enumerate() {
      const("txm.in" + str(i), v)
    }
    wire("ftx.out", "txm.in3", kind: "bus")
    note((119, y-tx), "Tx_Run, valid", anchor: "north-west", pad: 1.2)
    width((150, y-tx), 8)

    // Resets the RX FSM together with the TX
    put("rti", buf(inv: true), at: (142, 100), dir: "south")
    put("rta", gate("&"), at: (144, 92), dir: "south")
    wire("fsm.rt", "rti.in")
    note((143, 115), "rx_retrain", anchor: "west")
    wire("rti.out", "rta.in0")
    wire((150, 86), (150, 99), (146, 99), "rta.in1")
    flag((150, 86), "rst_ni", side: "south")
    wire(..vh("fsm.ready", "start.ready"))
    note((161, 126), "ready, pause", anchor: "south-west")
    wire(..hv("start.valid", "fsm.valid"), arrow: true)
    note((161, 120), "valid", anchor: "south-west")
    wire("ftok.out", "start.token")
    wire(..vh("start.pop", "ftx.rdy"), arrow: true)
    note((198, 109), "ready", anchor: "south-west")
    dot((184, y-tx))
    wire((184, y-tx), "start.last")
    note((184, 112), "last", anchor: "east")
    width((202, y-tx), 9)
  })

  section("RX PHY clock", {
    put("dd", reg(dom: "rx"), at: (108, y-rxd), anchor: "d", name: "data_d")
    put("dq", reg(dom: "rx"), at: (126, 48), anchor: "d", name: "data_q")
    put("shf", shifter(n: 2), at: (160, y-rx))
    put("det", block(title: "shift", sub: "detect", pattern: bits("00001111"),
      ports: (("i", "west", 7),
      ("o", "east", 7), ("synch", "south", 4), ("reading", "south", 12))), at: (134, 28))
    put("sh", reg(small: true, dom: "rx"), at: (148, 28), anchor: "d", name: "shift_q")
    put("rxf", fsm(20, 12, title: "RX FSM", dom: "rx", ports: (("rst", "west", 6),
      ("synch", "north", 6), ("reading", "north", 14), ("valid", "east", 6))), at: (134, 8))
    put("rst", sync(dom: "rx", reset: true), at: (128, 74), anchor: "q", dir: "west",
      name: "rstgen (4 stages)")
    put("del", fsm(18, 14, title: "delineator", pattern: window(), dom: "rx", ports: (
      ("i", "west", 7), ("o", "east", 7), ("valid", "south", 8))), at: (178, y-rx))
    put("drop", block(title: "overflow", sub: "drop, abort", pattern: drop, ports: (
      ("i", "west", 7), ("o", "east", 7))), at: (199, y-rx))

    wire("rxd.out", "dd.d", kind: "bus")
    wire(..hvh("dd.q", "shf.a", x: 152), kind: "bus")
    width((134, y-rxd), 8)
    dot((118, y-rxd))
    wire((118, y-rxd), (118, 28), "det.i", kind: "bus")
    dot((118, 48))
    wire((118, 48), "dq.d", kind: "bus")
    wire(..hvh("dq.q", "shf.b", x: 152), kind: "bus")
    width((140, 48), 8)
    wire("det.o", "sh.d", kind: "bus")
    wire(..hv("sh.q", "shf.s"), kind: "vec")
    width((156.5, 28), 4)
    wire("rxf.synch", "det.synch")
    wire("det.reading", "rxf.reading")
    note((130, 17.5), "synch", anchor: "east")
    note((138, 17.5), "reading", anchor: "west")
    wire(..vh("rta.out", "rst.rst"), arrow: false)
    wire("rst.q", (121, 74), (121, 8), "rxf.rst", arrow: true)
    wire(..hv("rxf.valid", "del.valid"))
    note((146, 8), "valid", anchor: "south-west")
    for (a, b, x, n) in (("shf.out", "del.i", 165.5, 8), ("del.o", "drop.i", 189, 9),
                         ("drop.o", "frx.in", 208.5, 10)) {
      wire(a, b, kind: "bus")
      width((x, y-rx), n)
    }
  })

  section("system clock", {
    put("cre", headed("credits", steps(), sub: "remote room", w: 16, dom: "sys", ports: (
      ("may", "north", 4), ("sent", "north", 12))), at: (x3 - 8, 80), anchor: "in")
    put("axi", interface(14, 65, "AXI", (
      ("sub port", "west", ("AW", "W", "AR")), ("mgr port", "west", ("R", "B")),
      ("mgr port", "east", ("AW", "W", "AR")), ("sub port", "east", ("R", "B"))),
      ports: (("tx", "west", 7), ("rx", "west", 58))), at: (x4, 80.5))

    section("transmit", {
      put("thr", headed("threshold", steps(limit: true), sub: "start bytes", w: 16, dom: "sys",
        ports: (("o", "west", 8), ("i", "west", 14))), at: (237, y-token), anchor: "o")
      put("out", block(title: "output", sub: "header, CRC",
        pattern: frame(), ports: (("w", "west", 7),
        ("e", "east", 7), ("s1", "south", 4))), at: (x1, y-tx))
      put("rep", headed("replay", ring("wr", "done", "rd", "rel"), sub: "until acked", w: 20,
        dom: "sys", ports: (("s", "south", 10),)), at: (x2 + 10, y-tx), anchor: "in", dir: "west")
      put("enc", funnel("encoder", sub: "pack beats", w: 18, lanes: channels, ports: (("e", "west", 8),
        ("w", "east", 8), ("s1", "south", 13), ("s2", "south", 5))), at: (x3, y-tx), dir: "west")

      wire("axi.tx", "enc.e", kind: "bus")
      wire("enc.w", "rep.in", kind: "bus")
      wire("rep.out", "out.e", kind: "bus")
      wire("out.w", "ftx.in", kind: "bus")
      width((257, y-tx), 9)
      dot((235, y-tx))
      wire((235, y-tx), (235, 120), "thr.i")
      wire("thr.o", "ftok.in")
    })

    section("receive", {
      put("dfr", block(title: "deframer", sub: "check CRC",
        pattern: frame(check: true), ports: (("w", "west", 7),
        ("e", "east", 7), ("n2", "north", 12))), at: (x1, y-rx))
      put("dec", funnel("decoder", sub: "seq check", w: 18, lanes: channels, split: true, ports: (
        ("w", "west", 8), ("e", "east", 8), ("n", "north", 9))), at: (x2, y-rx))
      put("sto", headed("RX storage", queues(..channels), w: 20, body: 12, dom: "sys",
        ports: (("n", "north", 10),)), at: (x3 - 10, y-rx), anchor: "in")
      wire("frx.out", "dfr.w", kind: "bus")
      width((246, y-rx), 10)
      wire("dfr.e", "dec.w", kind: "bus")
      width((284, y-rx), 8)
      wire("dec.e", "sto.in", kind: "bus")
      wire("sto.out", "axi.rx", kind: "bus")
    })

    section("link control", {
      // The received control block frees replay frames and credits
      wire(..vh("dfr.n2", "cre.in"), kind: "vec", dash: "dashed")
      note((277, 80), "control block", anchor: "south-west")
      dot((x2, 80))
      wire((x2, 80), "rep.s", kind: "vec", dash: "dashed")
      note((x2, 91), "ack, nak", anchor: "west")
      note((315, 80), "delivered", anchor: "south-east")
      wire("cre.may", "enc.s1")
      wire("enc.s2", "cre.sent")
      note((x3 - 4, 94.5), "may_send", anchor: "east")
      note((x3 + 4, 94.5), "sent", anchor: "west")
      // What the next control block to the remote reports
      wire("sto.n", (x3, 70), (x1 - 4, 70), "out.s1", kind: "vec", dash: "dashed", arrow: true)
      dot((x2, 70))
      wire("dec.n", (x2, 70), kind: "vec", dash: "dashed", arrow: false)
      note((x3 - 1, 70), "delivered", anchor: "south-east")
      note((x2 - 1, 70), "rx_seq, nak_req", anchor: "south-east")
    })

    section("registers", {
      put("scan", fsm(18, 20, title: "alink_scan", sub: ("capture", "shift", "apply"), dom: "sys",
        ports: (("clk", "west", 4), ("din", "west", 9), ("dout", "west", 17), ("e", "east", 10))),
        at: (252, -11))
      put("sys", sync(dom: "sys"), at: (xc + 4, y-sdo), anchor: "d", name: "sync")
      put("regs", reg-file("alink_config_reg", w: 28, dom: "sys"), at: (x1 + 8, -11),
        anchor: "in")
      // Two-phase clock, divided from clk_i
      wire("scan.clk", "chain.clk", color: "scan", arrow: true)
      note((160, y-sck), "scan_phi, scan_phi_bar: two phases from clk_i", anchor: "south",
        color: "scan")
      wire("scan.din", "chain.i")
      wire("chain.o", "sys.d")
      wire("sys.q", "scan.dout")
      wire("scan.e", "regs.in", kind: "vec", both: true)
    })
  })

  section("macro pins", {
    for (y, n) in ((y-pll, "PLLREADY"), (y-en, "TXCLKEN"), (y-txd, "TXDATA[7:0]"),
                   (y-txc, "TXCLKOUTN"), (y-rxd, "RXDATA[7:0]"), (y-rxc, "RXCLKOUT"),
                   (y-sck, "clk_p, clk_m"), (y-sdi, "din, load, load_chip"), (y-sdo, "dout")) {
      pin((xe, y), n)
    }
  })
  legend((312, 32), (
    ("bus", none, "data"),
    ("vec", none, "multi-bit"),
    ("sig", none, "control"),
    ("dash", none, "link control"),
    ("sig", "analog", "macro clock"),
    ("sig", "tx", "TX word clock"),
    ("sig", "rx", "RX word clock"),
    ("sig", "scan", "scan clock"),
  ))
})
