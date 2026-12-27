///|
fn alternating_wide_shift() -> @shift.Shift {
  {
    slots: 4,
    blocked: [],
    feeders: [
      { id: "R1", width: 1, starts: [], load: 2, unload: 1, locked: false, },
      {
        id: "WIDE_A",
        width: 3,
        starts: [1, 2],
        load: 10,
        unload: 7,
        locked: false,
      },
      {
        id: "WIDE_B",
        width: 3,
        starts: [1, 2],
        load: 10,
        unload: 7,
        locked: false,
      },
      { id: "BOT_IC", width: 1, starts: [], load: 3, unload: 2, locked: false, },
    ],
    initial: [0, 0, 0, 0],
    jobs: [
      { id: "A1-Top", need: ["R1", "WIDE_A"], },
      { id: "B1-Top", need: ["R1", "WIDE_B"], },
      { id: "A2-Top", need: ["R1", "WIDE_A"], },
      { id: "B2-Top", need: ["R1", "WIDE_B"], },
      { id: "A1-Bot", need: ["R1", "BOT_IC"], },
    ],
  }
}

///|
test "validate_precedences accepts DAGs and rejects unknown jobs, self-edges, duplicates, and cycles" {
  let s = alternating_wide_shift()
  let raw_dag =
    #|{"schema":1,"precedences":[{"before":"A1-Top","after":"A1-Bot"},{"before":"B1-Top","after":"B2-Top"}]}
  let dag = @shift.decode_precedences(raw_dag)
  let prereqs = @shift.validate_precedences(s, dag)
  assert_eq(prereqs.length(), 5)
  assert_eq(prereqs[4], [0])

  let invalid_cases : Array[Array[@shift.Precedence]] = [
    [{ before: "NO_SUCH", after: "A1-Top", }],
    [{ before: "A1-Top", after: "NO_SUCH", }],
    [{ before: "A1-Top", after: "A1-Top", }],
    [
      { before: "A1-Top", after: "B1-Top", },
      { before: "A1-Top", after: "B1-Top", },
    ],
    [
      { before: "A1-Top", after: "B1-Top", },
      { before: "B1-Top", after: "A1-Top", },
    ],
    [
      { before: "A1-Top", after: "B1-Top", },
      { before: "B1-Top", after: "A2-Top", },
      { before: "A2-Top", after: "B2-Top", },
      { before: "B2-Top", after: "A1-Top", },
    ],
  ]
  for edges in invalid_cases {
    let ok = try {
      ignore(@shift.validate_precedences(s, edges))
      true
    } catch {
      _ => false
    }
    assert_false(ok)
  }
}

///|
test "reorder_shift permutes jobs cleanly and rejects duplicates, missing jobs, or length mismatch" {
  let s = alternating_wide_shift()
  let r = @shift.reorder_shift(s, [
    "A1-Top", "A2-Top", "A1-Bot", "B1-Top", "B2-Top",
  ])
  assert_eq(r.jobs[1].id, "A2-Top")
  assert_eq(r.jobs[2].id, "A1-Bot")

  for
    bad in [
      ["A1-Top"],
      ["A1-Top", "A1-Top", "A2-Top", "B1-Top", "B2-Top"],
      ["A1-Top", "UNKNOWN", "A2-Top", "B1-Top", "B2-Top"],
    ] {
    let ok = try {
      ignore(@shift.reorder_shift(s, bad))
      true
    } catch {
      _ => false
    }
    assert_false(ok)
  }
}

///|
test "optimize_sequence eliminates wide-feeder thrashing while respecting Top->Bottom precedences" {
  let s = alternating_wide_shift()
  let prec : Array[@shift.Precedence] = [{ before: "A1-Top", after: "A1-Bot", }]
  let res = @shift.optimize_sequence(s, precedences=prec)
  assert_eq(res.status, "optimal")
  let fixed = res.fixed_cost.unwrap()
  let best = res.best_cost.unwrap()
  assert_true(best < fixed)
  assert_eq(res.saved_cost, Some(fixed - best))

  // Verify A1-Top appears strictly before A1-Bot
  let mut pos_top = -1
  let mut pos_bot = -1
  for idx, id in res.order {
    if id == "A1-Top" {
      pos_top = idx
    }
    if id == "A1-Bot" {
      pos_bot = idx
    }
  }
  assert_true(pos_top >= 0 && pos_bot > pos_top)

  let reordered = @shift.reorder_shift(s, res.order)
  let plan = res.plan.unwrap()
  assert_eq(@shift.verify(reordered, plan).cost, Some(best))
}

///|
test "optimize_sequence handles non-topological initial input where fixed_cost is None" {
  let s = alternating_wide_shift()
  // In initial order A1-Bot is at index 4, B2-Top at index 3; require A1-Bot before B1-Top
  let prec : Array[@shift.Precedence] = [
    { before: "A1-Top", after: "A1-Bot", },
    { before: "A1-Bot", after: "B1-Top", },
  ]
  let res = @shift.optimize_sequence(s, precedences=prec)
  assert_eq(res.status, "optimal")
  assert_true(res.fixed_cost is None)
  assert_true(res.saved_cost is None)
  let reordered = @shift.reorder_shift(s, res.order)
  assert_eq(@shift.verify(reordered, res.plan.unwrap()).cost, res.best_cost)
}

///|
test "optimize_sequence matches exhaustive topological brute-force enumeration" {
  let s : @shift.Shift = {
    slots: 5,
    blocked: [3],
    feeders: [
      { id: "F0", width: 1, starts: [], load: 3, unload: 2, locked: false, },
      { id: "F1", width: 2, starts: [1, 4], load: 7, unload: 5, locked: false, },
      { id: "F2", width: 2, starts: [1, 4], load: 8, unload: 4, locked: false, },
      { id: "F3", width: 2, starts: [4], load: 6, unload: 6, locked: false, },
    ],
    initial: [0, 1, 0, 0],
    jobs: [
      { id: "J0", need: ["F0", "F3"], },
      { id: "J1", need: ["F1", "F2"], },
      { id: "J2", need: ["F2", "F3"], },
      { id: "J3", need: ["F0", "F1"], },
    ],
  }
  let prec : Array[@shift.Precedence] = [{ before: "J1", after: "J3", }]
  let opt = @shift.optimize_sequence(s, precedences=prec)
  assert_eq(opt.status, "optimal")

  // Enumerate all 24 permutations of 0..4 and filter by J1 before J3
  let mut brute_min = 2147483647
  for a in 0..<4 {
    for b in 0..<4 {
      if b == a {
        continue
      }
      for c in 0..<4 {
        if c == a || c == b {
          continue
        }
        let d = 6 - a - b - c
        let perm = [a, b, c, d]
        let mut idx1 = -1
        let mut idx3 = -1
        for k, v in perm {
          if v == 1 {
            idx1 = k
          }
          if v == 3 {
            idx3 = k
          }
        }
        if idx1 > idx3 {
          continue
        }
        let ids = perm.map(v => s.jobs[v].id)
        let candidate_shift = @shift.reorder_shift(s, ids)
        let c_cost = @shift.solve(candidate_shift).plan.unwrap().cost
        if c_cost < brute_min {
          brute_min = c_cost
        }
      }
    }
  }
  assert_eq(opt.best_cost, Some(brute_min))
}

///|
test "optimize_sequence reports infeasible jobs, budget limits, and >12 job guard" {
  let impossible : @shift.Shift = {
    slots: 2,
    blocked: [],
    feeders: [
      { id: "W1", width: 2, starts: [], load: 2, unload: 2, locked: false, },
      { id: "W2", width: 2, starts: [], load: 2, unload: 2, locked: false, },
    ],
    initial: [0, 0],
    jobs: [{ id: "ok", need: ["W1"], }, { id: "boom", need: ["W1", "W2"], }],
  }
  assert_eq(@shift.optimize_sequence(impossible).status, "infeasible")
  assert_eq(
    @shift.optimize_sequence(alternating_wide_shift(), budget=1).status,
    "limit",
  )

  let thirteen_jobs : Array[@shift.Job] = Array::makei(13, i => {
    id: "J\{i}",
    need: ["R1"],
  })
  let too_many = { ..alternating_wide_shift(), jobs: thirteen_jobs, }
  let rejected = try {
    ignore(@shift.optimize_sequence(too_many))
    false
  } catch {
    _ => true
  }
  assert_true(rejected)
}

///|
test "ktns beats myopic greedy by retaining soon-needed feeders and avoiding contested connector slots" {
  // Slot 1..2 is needed by WIDE at step 2; at step 1 NARROW can go to slot 1 or slot 3.
  // Greedy picks first enumerated start (slot 1), forcing NARROW unload+reload at step 2!
  // KTNS sees future slot_pressure on [1..2] from WIDE and places NARROW at slot 3 immediately!
  let s : @shift.Shift = {
    slots: 3,
    blocked: [],
    feeders: [
      { id: "NARROW", width: 1, starts: [], load: 3, unload: 2, locked: false, },
      { id: "WIDE", width: 2, starts: [1], load: 3, unload: 2, locked: false, },
    ],
    initial: [0, 0],
    jobs: [
      { id: "step1", need: ["NARROW"], },
      { id: "step2", need: ["NARROW", "WIDE"], },
    ],
  }
  let g_plan = @shift.greedy(s)
  let k_res = @shift.ktns(s)
  let k_plan = k_res.plan.unwrap()
  assert_eq(g_plan.cost, 11)
  assert_eq(k_plan.cost, 6)
  assert_eq(@shift.verify(s, k_plan).cost, Some(6))
}

///|
test "ktns evicts far-future idle feeders before soon-needed idle feeders on full racks" {
  let s : @shift.Shift = {
    slots: 2,
    blocked: [],
    feeders: [
      { id: "FAR", width: 1, starts: [], load: 6, unload: 4, locked: false, },
      { id: "SOON", width: 1, starts: [], load: 6, unload: 4, locked: false, },
      { id: "MID", width: 1, starts: [], load: 3, unload: 2, locked: false, },
    ],
    initial: [1, 2, 0],
    jobs: [
      { id: "j1", need: ["MID"], },
      { id: "j2", need: ["SOON", "MID"], },
      { id: "j3", need: ["FAR"], },
    ],
  }
  let k_plan = @shift.ktns(s).plan.unwrap()
  assert_eq(@shift.verify(s, k_plan).cost, Some(k_plan.cost))
  // At j1, KTNS must evict FAR (needed at j3) rather than SOON (needed immediately at j2)
  assert_eq(k_plan.steps[0].positions[1], 2)
  assert_eq(k_plan.steps[0].positions[0], 0)
}

///|
test "ktns solves dense 10-slot permutation rack where exact solve hits catalog limit" {
  let feeders : Array[@shift.Feeder] = Array::makei(9, i => {
    id: "F\{i}",
    width: 1,
    starts: [],
    load: 4,
    unload: 2,
    locked: false,
  })
  let dense : @shift.Shift = {
    slots: 9,
    blocked: [],
    feeders,
    initial: Array::make(9, 0),
    jobs: [
      {
        id: "all9",
        need: ["F0", "F1", "F2", "F3", "F4", "F5", "F6", "F7", "F8"],
      },
      { id: "sub", need: ["F0", "F3", "F6", "F8"], },
    ],
  }
  assert_eq(@shift.solve(dense).status, "limit")
  let k = @shift.ktns(dense)
  assert_eq(k.status, "feasible")
  let plan = k.plan.unwrap()
  assert_eq(plan.cost, 36)
  assert_eq(@shift.verify(dense, plan).cost, Some(36))
}

///|
test "ktns handles maximum valid weight 100000 without Int32 eviction score overflow" {
  // Regression test for Int32 score overflow: at load=100000, unload=100000 across 10 jobs,
  // evict_score * 1000 reaches ~2 * 10^11 (exceeding Int32::max_value = 2,147,483,647).
  // Slot 1 holds HEAVY_SOON (needed at step 2), slot 2 is vacant. NEW_F must pick vacant slot 2!
  let jobs : Array[@shift.Job] = [{ id: "step0", need: ["NEW_F"], }]
  for k in 1..<10 {
    jobs.push({ id: "step\{k}", need: ["HEAVY_SOON", "NEW_F"], })
  }
  let s : @shift.Shift = {
    slots: 2,
    blocked: [],
    feeders: [
      {
        id: "HEAVY_SOON",
        width: 1,
        starts: [],
        load: 100000,
        unload: 100000,
        locked: false,
      },
      {
        id: "NEW_F",
        width: 1,
        starts: [],
        load: 100000,
        unload: 100000,
        locked: false,
      },
    ],
    initial: [1, 0],
    jobs,
  }
  let res = @shift.ktns(s)
  let plan = res.plan.unwrap()
  assert_eq(@shift.verify(s, plan).cost, Some(100000))
  assert_eq(plan.steps[0].positions, [1, 2])
}

///|
test "sequence_shift scales across 16-job and 64-job upper-endpoint shifts with precedence DAGs" {
  // 16-job alternating wide-feeder shift (>12 exact B&B threshold) with Top->Bottom precedences
  let jobs16 : Array[@shift.Job] = []
  let prec16 : Array[@shift.Precedence] = []
  for b in 0..<8 {
    let top = "B\{b}-Top"
    let bot = "B\{b}-Bot"
    let wide = if b % 2 == 0 { "WIDE_A" } else { "WIDE_B" }
    jobs16.push({ id: top, need: ["R1", wide], })
    jobs16.push({ id: bot, need: ["R1", "BOT_IC"], })
    prec16.push({ before: top, after: bot, })
  }
  let s16 : @shift.Shift = { ..alternating_wide_shift(), jobs: jobs16, }
  let out16 = @shift.sequence_shift(s16, precedences=prec16)
  assert_eq(out16.status, "feasible")
  let fixed16 = out16.fixed_cost.unwrap()
  let best16 = out16.best_cost.unwrap()
  assert_true(best16 < fixed16)
  // Every Bi-Top must appear before Bi-Bot
  let pos_map : Map[String, Int32] = Map([])
  for idx, id in out16.order {
    pos_map[id] = idx
  }
  for b in 0..<8 {
    assert_true(pos_map["B\{b}-Top"] < pos_map["B\{b}-Bot"])
  }
  let reord16 = @shift.reorder_shift(s16, out16.order)
  assert_eq(@shift.verify(reord16, out16.plan.unwrap()).cost, Some(best16))

  // Closed-interval upper endpoint: 64 jobs (`JOB_LIMIT = 64`)
  let jobs64 : Array[@shift.Job] = Array::makei(64, i => {
    id: "J\{i}",
    need: if i % 2 == 0 {
      ["R1", "WIDE_A"]
    } else {
      ["R1", "WIDE_B"]
    },
  })
  let prec64 : Array[@shift.Precedence] = [{ before: "J0", after: "J63", }]
  let s64 : @shift.Shift = { ..alternating_wide_shift(), jobs: jobs64, }
  let out64 = @shift.sequence_shift(s64, precedences=prec64, budget=300000)
  assert_eq(out64.status, "feasible")
  assert_true(out64.best_cost.unwrap() < out64.fixed_cost.unwrap())
  let reord64 = @shift.reorder_shift(s64, out64.order)
  assert_eq(@shift.verify(reord64, out64.plan.unwrap()).cost, out64.best_cost)
}
