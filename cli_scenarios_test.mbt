///|
test "tape_mm_to_slot_width: 8mm carrier maps to 1 slot" {
  assert_eq(@shift.tape_mm_to_slot_width(8), 1)
}

///|
test "tape_mm_to_slot_width: 12mm and 16mm carriers map to 2 slots" {
  assert_eq(@shift.tape_mm_to_slot_width(12), 2)
  assert_eq(@shift.tape_mm_to_slot_width(16), 2)
}

///|
test "tape_mm_to_slot_width: 24mm carrier maps to 3 slots" {
  assert_eq(@shift.tape_mm_to_slot_width(24), 3)
}

///|
test "tape_mm_to_slot_width: 32mm and 44mm carriers map to 4 slots" {
  assert_eq(@shift.tape_mm_to_slot_width(32), 4)
  assert_eq(@shift.tape_mm_to_slot_width(44), 4)
}

///|
test "tape_mm_to_slot_width: 48mm and 56mm carriers map to 5 slots" {
  assert_eq(@shift.tape_mm_to_slot_width(48), 5)
  assert_eq(@shift.tape_mm_to_slot_width(56), 5)
}

///|
test "openpnp xml: default side is Top and default enabled is true when attributes omitted" {
  let xml =
    #|<openpnp-board><placements>
    #|  <placement id="R1" part-id="R0402"/>
    #|</placements></openpnp-board>
  let ex = @shift.parse_openpnp_board_xml("Minimal", xml)
  assert_eq(ex.length(), 1)
  assert_eq(ex[0].side, "Top")
  assert_eq(ex[0].placed_rows, 1)
  assert_eq(ex[0].unique_parts, ["R0402"])
}

///|
test "openpnp xml: bottom-only board produces single Bottom extract with zero precedences" {
  let xml =
    #|<openpnp-board><placements>
    #|  <placement id="C1" side="Bottom" part-id="C0603" type="Place"/>
    #|  <placement id="C2" side="B.Cu" part-id="C0805" type="Place"/>
    #|</placements></openpnp-board>
  let ex = @shift.parse_openpnp_board_xml("BottomOnly", xml)
  assert_eq(ex.length(), 1)
  assert_eq(ex[0].side, "Bottom")
  assert_eq(ex[0].placed_rows, 2)
  let bundle = @shift.build_shift_from_extracts(4, [], ex)
  assert_eq(bundle.precedences.length(), 0)
  assert_eq(bundle.shift.jobs[0].id, "BottomOnly-Bottom")
}

///|
test "openpnp xml: placements outside <placements> container are ignored safely" {
  let xml =
    #|<openpnp-board>
    #|  <metadata><placement id="META" side="Top" part-id="NOPE"/></metadata>
    #|  <placements>
    #|    <placement id="R1" side="Top" part-id="REAL_PART" type="Place"/>
    #|  </placements>
    #|</openpnp-board>
  let ex = @shift.parse_openpnp_board_xml("Scoped", xml)
  assert_eq(ex[0].unique_parts, ["REAL_PART"])
}

///|
test "openpnp xml: board name with spaces and slashes is sanitized cleanly" {
  let xml =
    #|<openpnp-board><placements>
    #|  <placement id="R1" side="Top" part-id="R10K" type="Place"/>
    #|</placements></openpnp-board>
  let ex = @shift.parse_openpnp_board_xml("Rev A / Panel 1", xml)
  assert_eq(ex[0].board, "Rev_A___Panel_1")
}

///|
test "openpnp xml: blank board name is rejected" {
  let xml =
    #|<openpnp-board><placements><placement id="R1" part-id="R10K"/></placements></openpnp-board>
  let ok = try {
    ignore(@shift.parse_openpnp_board_xml("   ", xml))
    true
  } catch {
    _ => false
  }
  assert_false(ok)
}

///|
test "pnp csv: mpn column without package column uses raw mpn identifier" {
  let csv =
    #|Designator,MPN,Layer
    #|U1,STM32G071KBT6,Top
    #|U2,W25Q64JVSSIQ,Bottom
  let ex = @shift.parse_pnp_csv("McuCard", csv)
  assert_eq(ex.length(), 2)
  assert_eq(ex[0].unique_parts, ["STM32G071KBT6"])
  assert_eq(ex[1].unique_parts, ["W25Q64JVSSIQ"])
}

///|
test "pnp csv: value already containing package prefix is not double-prefixed" {
  let csv =
    #|Ref,Val,Package,Side
    #|R1,R0402-10K,R0402,Top
  let ex = @shift.parse_pnp_csv("NoDupPkg", csv)
  assert_eq(ex[0].unique_parts, ["R0402-10K"])
}

///|
test "pnp csv: missing side column defaults all rows to Top" {
  let csv =
    #|Ref,Val,Package
    #|R1,10K,0402
    #|C1,100N,0402
  let ex = @shift.parse_pnp_csv("SingleLayer", csv)
  assert_eq(ex.length(), 1)
  assert_eq(ex[0].side, "Top")
  assert_eq(ex[0].placed_rows, 2)
}

///|
test "pnp csv: mount values no, false, 0, ignore, fiducial, and exclude are filtered" {
  let csv =
    #|Ref,Val,Side,Mount
    #|R1,10K,Top,yes
    #|R2,20K,Top,no
    #|R3,30K,Top,false
    #|R4,40K,Top,0
    #|R5,50K,Top,ignore
    #|R6,60K,Top,fiducial
    #|R7,70K,Top,exclude
  let ex = @shift.parse_pnp_csv("MountFilter", csv)
  assert_eq(ex[0].total_rows, 7)
  assert_eq(ex[0].placed_rows, 1)
  assert_eq(ex[0].skipped_rows, 6)
  assert_eq(ex[0].unique_parts, ["10K"])
}

///|
test "build_shift_from_extracts: explicit width in CatalogItem overrides tape_mm" {
  let ex : Array[@shift.BoardExtract] = [
    {
      board: "B1",
      side: "Top",
      total_rows: 1,
      placed_rows: 1,
      skipped_rows: 0,
      unique_parts: ["TRAY_IC"],
    },
  ]
  let cat : Array[@shift.CatalogItem] = [
    {
      part_id: "TRAY_IC",
      feeder_id: "TRAY1",
      tape_mm: 0,
      width: 4,
      starts: [1],
      load: 15,
      unload: 10,
      locked: false,
      initial_slot: 0,
    },
  ]
  let bundle = @shift.build_shift_from_extracts(6, [], ex, catalog=cat)
  assert_eq(bundle.shift.feeders[0].width, 4)
  assert_eq(bundle.shift.feeders[0].load, 15)
}

///|
test "build_shift_from_extracts: rejects empty extracts array" {
  let ok = try {
    ignore(@shift.build_shift_from_extracts(8, [], []))
    true
  } catch {
    _ => false
  }
  assert_false(ok)
}

///|
test "build_shift_from_extracts: rejects duplicate catalog part_id" {
  let ex : Array[@shift.BoardExtract] = [
    {
      board: "B1",
      side: "Top",
      total_rows: 1,
      placed_rows: 1,
      skipped_rows: 0,
      unique_parts: ["P1"],
    },
  ]
  let cat : Array[@shift.CatalogItem] = [
    {
      part_id: "P1",
      feeder_id: "F1",
      tape_mm: 8,
      width: 0,
      starts: [],
      load: 2,
      unload: 1,
      locked: false,
      initial_slot: 0,
    },
    {
      part_id: "P1",
      feeder_id: "F2",
      tape_mm: 8,
      width: 0,
      starts: [],
      load: 2,
      unload: 1,
      locked: false,
      initial_slot: 0,
    },
  ]
  let ok = try {
    ignore(@shift.build_shift_from_extracts(4, [], ex, catalog=cat))
    true
  } catch {
    _ => false
  }
  assert_false(ok)
}

///|
test "build_shift_from_extracts: rejects duplicate feeder_id across distinct parts" {
  let ex : Array[@shift.BoardExtract] = [
    {
      board: "B1",
      side: "Top",
      total_rows: 2,
      placed_rows: 2,
      skipped_rows: 0,
      unique_parts: ["P1", "P2"],
    },
  ]
  let cat : Array[@shift.CatalogItem] = [
    {
      part_id: "P1",
      feeder_id: "SAME",
      tape_mm: 8,
      width: 0,
      starts: [],
      load: 2,
      unload: 1,
      locked: false,
      initial_slot: 0,
    },
    {
      part_id: "P2",
      feeder_id: "SAME",
      tape_mm: 8,
      width: 0,
      starts: [],
      load: 2,
      unload: 1,
      locked: false,
      initial_slot: 0,
    },
  ]
  let ok = try {
    ignore(@shift.build_shift_from_extracts(4, [], ex, catalog=cat))
    true
  } catch {
    _ => false
  }
  assert_false(ok)
}

///|
test "BoardExtract and CatalogItem JSON roundtrip preserves all fields" {
  let b : @shift.BoardExtract = {
    board: "Ctrl",
    side: "Top",
    total_rows: 10,
    placed_rows: 8,
    skipped_rows: 2,
    unique_parts: ["P1", "P2"],
  }
  let b2 : @shift.BoardExtract = @json.from_json(b.to_json())
  assert_eq(b2.board, "Ctrl")
  assert_eq(b2.placed_rows, 8)
  assert_eq(b2.unique_parts, ["P1", "P2"])

  let c : @shift.CatalogItem = {
    part_id: "P1",
    feeder_id: "F1",
    tape_mm: 16,
    width: 2,
    starts: [1, 3],
    load: 5,
    unload: 3,
    locked: true,
    initial_slot: 1,
  }
  let c2 : @shift.CatalogItem = @json.from_json(c.to_json())
  assert_eq(c2.part_id, "P1")
  assert_eq(c2.starts, [1, 3])
  assert_true(c2.locked)
}

///|
test "optimize_sequence: diamond precedence DAG enforces both middle branches between root and sink" {
  let s : @shift.Shift = {
    slots: 3,
    blocked: [],
    feeders: [
      { id: "A", width: 2, starts: [], load: 5, unload: 3, locked: false, },
      { id: "B", width: 2, starts: [], load: 5, unload: 3, locked: false, },
      { id: "C", width: 1, starts: [], load: 2, unload: 1, locked: false, },
    ],
    initial: [0, 0, 0],
    jobs: [
      { id: "sink", need: ["B", "C"], },
      { id: "mid1", need: ["A", "C"], },
      { id: "mid2", need: ["B"], },
      { id: "root", need: ["A"], },
    ],
  }
  let prec : Array[@shift.Precedence] = [
    { before: "root", after: "mid1", },
    { before: "root", after: "mid2", },
    { before: "mid1", after: "sink", },
    { before: "mid2", after: "sink", },
  ]
  let out = @shift.optimize_sequence(s, precedences=prec)
  assert_eq(out.status, "optimal")
  assert_eq(out.order[0], "root")
  assert_eq(out.order[3], "sink")
  // Grouping root -> mid1 (both need A) -> mid2 -> sink (both need B) avoids reloading A and B!
  assert_eq(out.order, ["root", "mid1", "mid2", "sink"])
}

///|
test "optimize_sequence: rejects budget 0 and budget 2000001" {
  let s : @shift.Shift = {
    slots: 2,
    blocked: [],
    feeders: [
      { id: "F1", width: 1, starts: [], load: 1, unload: 1, locked: false, },
    ],
    initial: [0],
    jobs: [{ id: "j1", need: ["F1"], }],
  }
  for bad in [0, -5, 2000001] {
    let ok = try {
      ignore(@shift.optimize_sequence(s, budget=bad))
      true
    } catch {
      _ => false
    }
    assert_false(ok)
  }
}

///|
test "ktns: rejects budget 0 and budget 2000001" {
  let s : @shift.Shift = {
    slots: 2,
    blocked: [],
    feeders: [
      { id: "F1", width: 1, starts: [], load: 1, unload: 1, locked: false, },
    ],
    initial: [0],
    jobs: [{ id: "j1", need: ["F1"], }],
  }
  for bad in [0, -1, 2000001] {
    let ok = try {
      ignore(@shift.ktns(s, budget=bad))
      true
    } catch {
      _ => false
    }
    assert_false(ok)
  }
}

///|
test "ktns: falls back to backtracking when mounted required narrow feeder blocks wide required feeder" {
  // At j1, NARROW is mounted at slot 2. At j2, both NARROW and WIDE(width=2, on 3-slot rack) are required.
  // WIDE can only start at 1 (covering [1,2]) or 2 (covering [2,3]) — both overlap slot 2!
  // So NARROW must shift from slot 2 to slot 1 or 3 via backtracking fallback!
  let s : @shift.Shift = {
    slots: 3,
    blocked: [],
    feeders: [
      { id: "NARROW", width: 1, starts: [], load: 2, unload: 1, locked: false, },
      { id: "WIDE", width: 2, starts: [], load: 4, unload: 2, locked: false, },
    ],
    initial: [2, 0],
    jobs: [
      { id: "j1", need: ["NARROW"], },
      { id: "j2", need: ["NARROW", "WIDE"], },
    ],
  }
  let res = @shift.ktns(s)
  assert_eq(res.status, "feasible")
  let plan = res.plan.unwrap()
  assert_eq(@shift.verify(s, plan).cost, Some(plan.cost))
}

///|
test "ktns: returns limit cleanly when budget is exhausted" {
  let s : @shift.Shift = {
    slots: 5,
    blocked: [],
    feeders: [
      { id: "F1", width: 1, starts: [], load: 2, unload: 1, locked: false, },
      { id: "F2", width: 1, starts: [], load: 2, unload: 1, locked: false, },
      { id: "F3", width: 1, starts: [], load: 2, unload: 1, locked: false, },
    ],
    initial: [0, 0, 0],
    jobs: [{ id: "j1", need: ["F1", "F2", "F3"], }],
  }
  assert_eq(@shift.ktns(s, budget=1).status, "limit")
}

///|
test "repair_plan: empty newly_blocked array preserves verified optimal plan with zero delta" {
  let s : @shift.Shift = {
    slots: 3,
    blocked: [],
    feeders: [
      { id: "F1", width: 1, starts: [], load: 2, unload: 1, locked: false, },
      { id: "F2", width: 1, starts: [], load: 3, unload: 2, locked: false, },
    ],
    initial: [1, 0],
    jobs: [{ id: "j1", need: ["F1"], }, { id: "j2", need: ["F1", "F2"], }],
  }
  let base = @shift.solve(s).plan.unwrap()
  let rep = @shift.repair_plan(s, base, 2, [])
  assert_eq(rep.status, "optimal")
  assert_eq(rep.delta_cost, Some(0))
  assert_eq(rep.disrupted_slots, 0)
  assert_eq(rep.evicted_feeders, [])
}

///|
test "repair_plan: already-blocked slot re-reported in newly_blocked is idempotent" {
  let s : @shift.Shift = {
    slots: 3,
    blocked: [3],
    feeders: [
      { id: "F1", width: 1, starts: [], load: 2, unload: 1, locked: false, },
      { id: "F2", width: 1, starts: [], load: 3, unload: 2, locked: false, },
    ],
    initial: [1, 0],
    jobs: [{ id: "j1", need: ["F1"], }, { id: "j2", need: ["F1", "F2"], }],
  }
  let base = @shift.solve(s).plan.unwrap()
  let rep = @shift.repair_plan(s, base, 1, [3])
  assert_eq(rep.status, "optimal")
  assert_eq(rep.delta_cost, Some(0))
}

///|
test "repair_plan: returns limit when budget is 1 on multi-choice suffix" {
  let s : @shift.Shift = {
    slots: 5,
    blocked: [],
    feeders: [
      { id: "F1", width: 1, starts: [], load: 2, unload: 1, locked: false, },
      { id: "F2", width: 1, starts: [], load: 2, unload: 1, locked: false, },
    ],
    initial: [0, 0],
    jobs: [{ id: "j1", need: ["F1", "F2"], }],
  }
  let base = @shift.solve(s).plan.unwrap()
  assert_eq(@shift.repair_plan(s, base, 1, [5], budget=1).status, "limit")
}

///|
test "cluster_families: returns limit when budget is 1" {
  let s : @shift.Shift = {
    slots: 4,
    blocked: [],
    feeders: [
      { id: "F1", width: 1, starts: [], load: 2, unload: 1, locked: false, },
      { id: "F2", width: 1, starts: [], load: 2, unload: 1, locked: false, },
    ],
    initial: [0, 0],
    jobs: [{ id: "j1", need: ["F1"], }, { id: "j2", need: ["F2"], }],
  }
  assert_eq(@shift.cluster_families(s, budget=1).status, "limit")
}

///|
test "cluster_families: singleton families when every pair of jobs exceeds rack width" {
  let s : @shift.Shift = {
    slots: 3,
    blocked: [],
    feeders: [
      { id: "A", width: 2, starts: [], load: 4, unload: 2, locked: false, },
      { id: "B", width: 2, starts: [], load: 4, unload: 2, locked: false, },
      { id: "C", width: 2, starts: [], load: 4, unload: 2, locked: false, },
    ],
    initial: [0, 0, 0],
    jobs: [
      { id: "j1", need: ["A"], },
      { id: "j2", need: ["B"], },
      { id: "j3", need: ["C"], },
    ],
  }
  let fam = @shift.cluster_families(s)
  assert_eq(fam.status, "optimal")
  assert_eq(fam.family_count, 3)
  assert_eq(@shift.verify(s, fam.plan.unwrap()).cost, fam.total_cost)
}

///|
test "audit_plan, compare_plans, and render_rack_ascii reject tampered unverified plans" {
  let s : @shift.Shift = {
    slots: 2,
    blocked: [],
    feeders: [
      { id: "F1", width: 1, starts: [], load: 2, unload: 1, locked: false, },
    ],
    initial: [0],
    jobs: [{ id: "j1", need: ["F1"], }],
  }
  let valid = @shift.solve(s).plan.unwrap()
  let bad = { ..valid, cost: 999, }

  let a_ok = try {
    ignore(@shift.audit_plan(s, bad))
    true
  } catch {
    _ => false
  }
  assert_false(a_ok)

  let c_ok = try {
    ignore(@shift.compare_plans(s, valid, bad))
    true
  } catch {
    _ => false
  }
  assert_false(c_ok)

  let r_ok = try {
    ignore(@shift.render_rack_ascii(s, bad))
    true
  } catch {
    _ => false
  }
  assert_false(r_ok)
}

///|
test "render_rack_ascii pads short 1-char feeder IDs cleanly with underscores" {
  let s : @shift.Shift = {
    slots: 2,
    blocked: [],
    feeders: [
      { id: "X", width: 1, starts: [1], load: 2, unload: 1, locked: false, },
    ],
    initial: [0],
    jobs: [{ id: "j1", need: ["X"], }],
  }
  let plan = @shift.solve(s).plan.unwrap()
  let ascii = @shift.render_rack_ascii(s, plan)
  assert_true(ascii.contains("[X__]"))
  assert_true(ascii.contains("  .  "))
}

///|
test "SequenceOutcome, RepairOutcome, and FamilyOutcome serialize JSON cleanly" {
  let s : @shift.Shift = {
    slots: 3,
    blocked: [],
    feeders: [
      { id: "F1", width: 1, starts: [], load: 2, unload: 1, locked: false, },
      { id: "F2", width: 1, starts: [], load: 2, unload: 1, locked: false, },
    ],
    initial: [0, 0],
    jobs: [{ id: "j1", need: ["F1"], }, { id: "j2", need: ["F1", "F2"], }],
  }
  let seq = @shift.optimize_sequence(s)
  assert_true(seq.to_json().stringify().contains("\"status\":\"optimal\""))
  let rep = @shift.repair_plan(s, seq.plan.unwrap(), 2, [3])
  assert_true(rep.to_json().stringify().contains("\"repaired_cost\":4"))
  let fam = @shift.cluster_families(s)
  assert_true(fam.to_json().stringify().contains("\"family_count\":1"))
}
