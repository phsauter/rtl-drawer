#import "@local/rtlfig:0.1.0": *

// Config apply of the alink controller: the apply FSM in the system clock, and the hold it
// sends into the TX PHY clock, which acknowledges it from Tx_Start
#let (y-hold-i, y-hold, y-tx-held, y-held, y-pll) = (138, 126, 88, 78, 64)
#let xb = 178   // clock boundary

#schematic({
  section("regions", {
    region((4, 26), (xb - 2, 156), "system clock", dom: "sys", sub: "clk_i", clk: 110)
    region((xb + 2, 58), (262, 156), "TX PHY clock", dom: "tx", sub: "TXCLKOUTN", clk: 110)
  })
  section("modules", {
    span(4, xb - 2, 166, "alink_top")
    span(xb + 2, 262, 166, "alink_phy_ctrl")
  })

  section("software", {
    put("regs", reg-file("alink_config_reg", columns: ("staged", "status"), w: 28, dom: "sys",
      ports: (("apply", "east", 16),)), at: (31, 128.5))
    put("scan", block(22, 14, title: "alink_scan", sub: "shift, load chip",
      ports: (("req", "east", 6), ("grant", "east", 12), ("chain", "west", 7))), at: (34, 93))
    wire("scan.chain", (4, 93))
    flag((4, 93), "PHY scan chain", kind: "out")
  })

  section("apply FSM", {
    put("fsm", fsm(34, 40, title: "alink_apply",
      sub: ("Idle → SendStop → Quiet", "→ Halt → Hold → Apply", "→ Release → SendGo"),
      dom: "sys", ports: (("apply", "west", 6), ("req", "west", 12), ("grant", "west", 18),
        ("hold", "east", 6), ("held-ok", "east", 26), ("may-hold", "east", 38),
        ("load", "north", 17), ("ctl", "south", 4), ("ctl-rx", "south", 13),
        ("block", "south", 22), ("drained", "south", 31))), at: (92, 86))
    wire(..hvh("regs.apply", "fsm.apply", x: 65))
    note((56, 121), "link_ctrl.apply", anchor: "south")
    wire("scan.req", "fsm.req")
    note((60, 94), "scan_req", anchor: "south")
    wire("fsm.grant", "scan.grant", arrow: true)
    note((60, 88), "scan_grant", anchor: "south")
    // Registered, as it crosses into the TX PHY clock
    put("hold", reg(small: true, dom: "sys"), at: (114, 100), anchor: "d", name: "hold_o")
    wire("fsm.hold", "hold.d")
    wire("hold.q", (120, 100), (120, y-hold), (xb + 5, y-hold))
    note((150, y-hold), "apply_hold", anchor: "south")
  })

  section("staged settings", {
    put("cfg", reg(dom: "sys"), at: (100, 132), anchor: "d", name: "cfg_q")
    wire("regs.out", (70, 125), (70, 132), "cfg.d", kind: "vec")
    note((57, 125), "staged", anchor: "south")
    wire("fsm.load", (92, 139), "cfg.en", arrow: true)
    note((92, 110), "load", anchor: "west")
    wire("cfg.q", (112, 132), (112, 146), (228, 146), (228, 131), kind: "vec")
    note((150, 146), "tx_* timing", anchor: "south")
  })

  section("data link layer", {
    put("dll", block(30, 30, title: "data link layer",
      sub: ("blocks new AW, AR", "CTL ends its frame"),
      ports: (("axi", "west", 15), ("ctl", "east", 6),
        ("ctl-rx", "east", 12), ("block", "east", 18),
        ("drained", "east", 24))), at: (30, 47))
    wire((4, 47), "dll.axi", kind: "bus")
    flag((4, 47), "axi_tx_req_i")
    wire("fsm.ctl", (79, 56), "dll.ctl", kind: "vec")
    note((62, 56), "CTL: STOP, DRAINED, GO", anchor: "south")
    wire("dll.ctl-rx", (88, 50), "fsm.ctl-rx", kind: "vec", arrow: true)
    note((62, 50), "CTL received", anchor: "south")
    wire("fsm.block", (97, 44), "dll.block")
    note((62, 44), "block, frame_stop", anchor: "south")
    wire("dll.drained", (106, 38), "fsm.drained", arrow: true)
    note((62, 38), "drained, reported, out_idle", anchor: "south")
  })

  section("acknowledgement", {
    // Synchronizers just behind the boundary, on the side of their target
    put("s-th", sync(dom: "sys"), at: (xb - 5, y-tx-held), anchor: "d", dir: "west",
      name: "tx_held", name-at: "north")
    put("s-ah", sync(dom: "sys"), at: (xb - 5, y-held), anchor: "d", dir: "west",
      name: "apply_held")
    put("s-pr", sync(dom: "sys"), at: (xb - 5, y-pll), anchor: "d", dir: "west",
      name: "pll_ready")
    // held_ok = apply_held || (!pll_ready && tx_held): without PLLREADY the TX clock may stop
    put("and-h", gate("&"), at: (140, 86), dir: "west")
    put("or-h", gate("≥1"), at: (128, 80), dir: "west")
    wire("s-th.q", "and-h.in0")
    wire("s-ah.q", "or-h.in1")
    wire("and-h.out", (134, 86), (134, 82), "or-h.in0")
    wire("or-h.out", "fsm.held-ok", arrow: true)
    note((117, 80), "held_ok", anchor: "south")
    // may_hold = !apply_held || !pll_ready: the last hold has been released
    put("inv-a", buf(inv: true), at: (158, 76), anchor: "in", dir: "south")
    put("inv-p", buf(inv: true), at: (163, y-pll), anchor: "in", dir: "west")
    put("or-m", gate("≥1"), at: (128, 68), dir: "west")
    dot((158, y-held))
    wire((158, y-held), "inv-a.in")
    wire("inv-a.out", (158, 70), "or-m.in0")
    wire("s-pr.q", "inv-p.in")
    wire("inv-p.out", (146, y-pll), (146, 66), "or-m.in1")
    dot((146, 66))
    wire((146, 66), (146, 84), "and-h.in1")
    wire("or-m.out", "fsm.may-hold", arrow: true)
    note((117, 68), "may_hold", anchor: "south")
  })

  section("TX PHY clock", {
    put("t-hold", sync(dom: "tx"), at: (xb + 5, y-hold-i), anchor: "d")
    put("t-ah", sync(dom: "tx"), at: (xb + 5, y-hold), anchor: "d")
    put("or-t", gate("≥1"), at: (207, 128))
    put("tx", fsm(24, 30, title: "TX FSM", sub: ("Tx_Start … Tx_Run",), dom: "tx",
      ports: (("hold", "west", 3), ("cfg", "north", 12), ("start", "south", 6),
        ("pll", "south", 22))), at: (228, 116))
    wire((160, y-hold-i), "t-hold.d")
    note((160, y-hold-i), "link_ctrl.hold, retrain", anchor: "east")
    wire("t-hold.q", (199, y-hold-i), (199, 130), "or-t.in0")
    wire("t-ah.q", "or-t.in1")
    wire("or-t.out", "tx.hold")
    // The acknowledgement needs the TX in Tx_Start and the apply hold seen
    put("and-t", gate("&"), at: (196, 94), dir: "south")
    dot((194, y-hold))
    wire((194, y-hold), "and-t.in0")
    wire("tx.start", (222, 99), (198, 99), "and-t.in1")
    note((210, 99), "Tx_Start", anchor: "south")
    dot((222, 99))
    put("r-th", reg(small: true, dom: "tx"), at: (190, y-tx-held), anchor: "d", dir: "west")
    put("r-ah", reg(small: true, dom: "tx"), at: (190, y-held), anchor: "d", dir: "west")
    wire((222, 99), (222, y-tx-held), "r-th.d")
    wire("and-t.out", (196, y-held), "r-ah.d")
    wire("r-th.q", "s-th.d")
    wire("r-ah.q", "s-ah.d")
    put("t-pr", sync(dom: "tx"), at: (238, 72), anchor: "d", dir: "north")
    wire("t-pr.q", "tx.pll")
  })

  wire((262, y-pll), "s-pr.d")
  dot((238, y-pll))
  wire((238, y-pll), "t-pr.d")
  flag((262, y-pll), "PLLREADY", side: "east")
})
