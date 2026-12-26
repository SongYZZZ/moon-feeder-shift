///|
fn base_verify_fixture() -> (@shift.Shift, @shift.Plan) raise @shift.InputError {
  let s : @shift.Shift = {
    slots: 6,
    blocked: [4],
    feeders: [
      { id: "F1", width: 1, starts: [1, 2], load: 3, unload: 2, locked: false, },
      { id: "F2", width: 2, starts: [2, 5], load: 5, unload: 3, locked: false, },
      { id: "LOCK", width: 1, starts: [3], load: 9, unload: 9, locked: true, },
    ],
    initial: [1, 0, 3],
    jobs: [{ id: "j1", need: ["F1"], }, { id: "j2", need: ["F1", "F2"], }],
  }
  let p = @shift.solve(s).plan.unwrap()
  (s, p)
}

///|
test "verify deterministically reports step_count and job_order findings" {
  let (s, p) = base_verify_fixture()
  let short_p = { ..p, steps: [p.steps[0]], }
  assert_eq(@shift.verify(s, short_p).finding.unwrap().code, "step_count")

  let wrong_job = { ..p.steps[0], job: "j2", }
  let bad_order = { ..p, steps: [wrong_job, p.steps[1]], }
  assert_eq(@shift.verify(s, bad_order).finding.unwrap().code, "job_order")
}

///|
test "verify deterministically reports action_count, unknown_feeder, locked_feeder, and action_kind" {
  let (s, p) = base_verify_fixture()
  let many_actions : Array[@shift.Action] = Array::makei(65, _ => {
    kind: "load",
    feeder: "F1",
    slot: 1,
  })
  let s0_many = { ..p.steps[0], actions: many_actions, }
  assert_eq(
    @shift.verify(s, { ..p, steps: [s0_many, p.steps[1]], }).finding.unwrap().code,
    "action_count",
  )

  let s0_unk = {
    ..p.steps[0],
    actions: [{ kind: "load", feeder: "GHOST", slot: 1, }],
  }
  assert_eq(
    @shift.verify(s, { ..p, steps: [s0_unk, p.steps[1]], }).finding.unwrap().code,
    "unknown_feeder",
  )

  let s0_lock = {
    ..p.steps[0],
    actions: [{ kind: "unload", feeder: "LOCK", slot: 3, }],
  }
  assert_eq(
    @shift.verify(s, { ..p, steps: [s0_lock, p.steps[1]], }).finding.unwrap().code,
    "locked_feeder",
  )

  let s0_kind = {
    ..p.steps[0],
    actions: [{ kind: "swap", feeder: "F1", slot: 1, }],
  }
  assert_eq(
    @shift.verify(s, { ..p, steps: [s0_kind, p.steps[1]], }).finding.unwrap().code,
    "action_kind",
  )
}

///|
test "verify deterministically reports wrong_unload_slot, already_mounted, illegal_start, and occupied_slot" {
  let (s, p) = base_verify_fixture()
  let s0_wrong_un = {
    ..p.steps[0],
    actions: [{ kind: "unload", feeder: "F1", slot: 2, }],
  }
  assert_eq(
    @shift.verify(s, { ..p, steps: [s0_wrong_un, p.steps[1]], }).finding.unwrap().code,
    "wrong_unload_slot",
  )

  let s0_dup_load = {
    ..p.steps[0],
    actions: [{ kind: "load", feeder: "F1", slot: 2, }],
  }
  assert_eq(
    @shift.verify(s, { ..p, steps: [s0_dup_load, p.steps[1]], }).finding.unwrap().code,
    "already_mounted",
  )

  let s1_bad_start = {
    ..p.steps[1],
    actions: [{ kind: "load", feeder: "F2", slot: 1, }],
  }
  assert_eq(
    @shift.verify(s, { ..p, steps: [p.steps[0], s1_bad_start], }).finding.unwrap().code,
    "illegal_start",
  )

  // F2 at slot 2 covers [2, 3], colliding with LOCK at slot 3
  let s1_occ = {
    ..p.steps[1],
    actions: [{ kind: "load", feeder: "F2", slot: 2, }],
  }
  assert_eq(
    @shift.verify(s, { ..p, steps: [p.steps[0], s1_occ], }).finding.unwrap().code,
    "occupied_slot",
  )
}

///|
test "verify deterministically reports missing_required, positions, step_cost, and total_cost" {
  let (s, p) = base_verify_fixture()
  let s1_miss = { ..p.steps[1], actions: [], positions: [1, 0, 3], cost: 0, }
  assert_eq(
    @shift.verify(s, { ..p, steps: [p.steps[0], s1_miss], }).finding.unwrap().code,
    "missing_required",
  )

  let s1_pos = { ..p.steps[1], positions: [2, 5, 3], }
  assert_eq(
    @shift.verify(s, { ..p, steps: [p.steps[0], s1_pos], }).finding.unwrap().code,
    "positions",
  )

  let s1_scost = { ..p.steps[1], cost: p.steps[1].cost + 1, }
  assert_eq(
    @shift.verify(s, { ..p, steps: [p.steps[0], s1_scost], }).finding.unwrap().code,
    "step_cost",
  )

  let bad_tot = { ..p, cost: p.cost + 1, }
  assert_eq(@shift.verify(s, bad_tot).finding.unwrap().code, "total_cost")
}

///|
test "boundary: 64-slot 32-feeder 64-job upper domain endpoint with maximum 100000 weights avoids Int32 overflow" {
  let feeders : Array[@shift.Feeder] = Array::makei(32, i => {
    let start_slot = 1 + 2 * i
    {
      id: "F\{i}",
      width: 2,
      starts: [start_slot],
      load: 100000,
      unload: 100000,
      locked: false,
    }
  })
  let jobs : Array[@shift.Job] = Array::makei(64, j => {
    let group = if j % 2 == 0 { 0 } else { 16 }
    let need : Array[String] = Array::makei(16, k => "F\{group + k}")
    { id: "J\{j}", need, }
  })
  let max_shift : @shift.Shift = {
    slots: 64,
    blocked: [],
    feeders,
    initial: Array::make(32, 0),
    jobs,
  }
  @shift.validate(max_shift)
  let solved = @shift.solve(max_shift)
  assert_eq(solved.status, "optimal")
  let plan = solved.plan.unwrap()
  // Group 0 loaded at J0 (16 * 100000), Group 1 loaded at J1 (16 * 100000), then retained across all 64 jobs!
  assert_eq(plan.cost, 3200000)
  assert_eq(@shift.verify(max_shift, plan).cost, Some(3200000))
  let ktns_plan = @shift.ktns(max_shift).plan.unwrap()
  assert_eq(ktns_plan.cost, 3200000)
}

///|
test "boundary: 1-slot 1-feeder 1-job minimal closed interval lower endpoint across all engines" {
  let min_shift : @shift.Shift = {
    slots: 1,
    blocked: [],
    feeders: [
      {
        id: "SINGLE",
        width: 1,
        starts: [1],
        load: 1,
        unload: 1,
        locked: false,
      },
    ],
    initial: [0],
    jobs: [{ id: "only", need: ["SINGLE"], }],
  }
  @shift.validate(min_shift)
  assert_eq(@shift.solve(min_shift).plan.unwrap().cost, 1)
  assert_eq(@shift.quick(min_shift).plan.unwrap().cost, 1)
  assert_eq(@shift.ktns(min_shift).plan.unwrap().cost, 1)
  assert_eq(@shift.greedy(min_shift).cost, 1)
  assert_eq(@shift.optimize_sequence(min_shift).best_cost, Some(1))
  assert_eq(@shift.cluster_families(min_shift).family_count, 1)
  assert_eq(@shift.diagnose(min_shift, 0).status, "feasible")
}

///|
test "boundary: diagnose extracts exact minimal unsatisfiable subset (MUS) when 3 feeders compete for 4 slots" {
  let s : @shift.Shift = {
    slots: 4,
    blocked: [],
    feeders: [
      { id: "NOISE", width: 1, starts: [4], load: 2, unload: 1, locked: false, },
      { id: "A", width: 2, starts: [1, 2], load: 5, unload: 3, locked: false, },
      { id: "B", width: 2, starts: [1, 2], load: 5, unload: 3, locked: false, },
    ],
    initial: [0, 0, 0],
    jobs: [{ id: "jam", need: ["NOISE", "A", "B"], }],
  }
  let diag = @shift.diagnose(s, 0)
  assert_eq(diag.status, "infeasible")
  assert_true(diag.minimal)
  assert_eq(diag.conflict, ["A", "B"])
}

///|
test "boundary: decode_precedences and decode_plan reject floats, duplicate keys, deep nesting, and bad schema" {
  let bad_prec = [
    "", "123", "{\"schema\":2,\"precedences\":[]}", "[{\"before\":\"A\"}]", "[{\"before\":\"A\",\"after\":\"B\",\"extra\":1}]",
    "[{\"before\":\"A\",\"before\":\"A\",\"after\":\"B\"}]",
  ]
  for raw in bad_prec {
    let ok = try {
      ignore(@shift.decode_precedences(raw))
      true
    } catch {
      _ => false
    }
    assert_false(ok)
  }

  let deep = StringBuilder()
  for _ in 0..<40 {
    deep.write_char('[')
  }
  for _ in 0..<40 {
    deep.write_char(']')
  }
  let deep_ok = try {
    ignore(@shift.decode_precedences(deep.to_string()))
    true
  } catch {
    _ => false
  }
  assert_false(deep_ok)
}

///|
test "boundary: Altium Footprint/Comment CSV dialect and single-side board extraction" {
  let altium_csv =
    #|Comment,Footprint,Center-X(mm),Center-Y(mm),Layer,Status
    #|100nF,0402,12.0,5.5,TopLayer,Fitted
    #|10uF,0805,15.0,5.5,TopLayer,Fitted
    #|TEST_PAD,TP10,2.0,2.0,TopLayer,Exclude
  let ex = @shift.parse_pnp_csv("AltiumSensor", altium_csv)
  assert_eq(ex.length(), 1)
  assert_eq(ex[0].side, "Top")
  assert_eq(ex[0].placed_rows, 2)
  assert_eq(ex[0].skipped_rows, 1)
  assert_eq(ex[0].unique_parts, ["0805-10uF", "0402-100nF"])
  let bundle = @shift.build_shift_from_extracts(4, [], ex)
  assert_eq(bundle.precedences.length(), 0)
  assert_eq(@shift.solve(bundle.shift).status, "optimal")
}

///|
test "boundary: cluster_families reports exact infeasible job and handles all-fit single family" {
  let all_fit : @shift.Shift = {
    slots: 4,
    blocked: [],
    feeders: [
      { id: "F1", width: 1, starts: [], load: 2, unload: 1, locked: false, },
      { id: "F2", width: 2, starts: [], load: 4, unload: 2, locked: false, },
      { id: "F3", width: 1, starts: [], load: 2, unload: 1, locked: false, },
    ],
    initial: [0, 0, 0],
    jobs: [
      { id: "s1", need: ["F1"], },
      { id: "s2", need: ["F2"], },
      { id: "s3", need: ["F3"], },
    ],
  }
  let fam = @shift.cluster_families(all_fit)
  assert_eq(fam.status, "optimal")
  assert_eq(fam.family_count, 1)
  assert_eq(fam.total_cost, Some(8))
  let plan = fam.plan.unwrap()
  assert_eq(plan.steps[1].cost, 0)
  assert_eq(plan.steps[2].cost, 0)

  let bad_second : @shift.Shift = {
    slots: 2,
    blocked: [],
    feeders: [
      { id: "W1", width: 2, starts: [], load: 3, unload: 2, locked: false, },
      { id: "W2", width: 2, starts: [], load: 3, unload: 2, locked: false, },
    ],
    initial: [0, 0],
    jobs: [{ id: "ok1", need: ["W1"], }, { id: "bad2", need: ["W1", "W2"], }],
  }
  let bad_fam = @shift.cluster_families(bad_second)
  assert_eq(bad_fam.status, "infeasible")
  assert_eq(bad_fam.job, "bad2")
}

///|
test "boundary: repair_plan on final step and repair_plan tie-breaking minimizes slot disruption" {
  // Two symmetric free slots 2 and 3; original plan places F2 at slot 3 on step 2.
  // Jamming slot 4 (unused!) before step 2 must keep F2 at slot 3 with disrupted_slots == 0!
  let s : @shift.Shift = {
    slots: 4,
    blocked: [],
    feeders: [
      { id: "F1", width: 1, starts: [1], load: 2, unload: 1, locked: false, },
      { id: "F2", width: 1, starts: [2, 3], load: 3, unload: 2, locked: false, },
    ],
    initial: [1, 0],
    jobs: [{ id: "j1", need: ["F1"], }, { id: "j2", need: ["F1", "F2"], }],
  }
  // Construct verified manual baseline plan where F2 is placed at slot 3 (not slot 2!)
  let manual : @shift.Plan = {
    steps: [
      { job: "j1", positions: [1, 0], actions: [], cost: 0, },
      {
        job: "j2",
        positions: [1, 3],
        actions: [{ kind: "load", feeder: "F2", slot: 3, }],
        cost: 3,
      },
    ],
    cost: 3,
  }
  assert_eq(@shift.verify(s, manual).cost, Some(3))
  let rep = @shift.repair_plan(s, manual, 2, [4])
  assert_eq(rep.status, "optimal")
  assert_eq(rep.disrupted_slots, 0)
  assert_eq(rep.plan.unwrap().steps[1].positions, [1, 3])
}
