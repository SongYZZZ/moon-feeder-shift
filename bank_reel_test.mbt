///|
test "plan_bank_split enforces non-straddling boundary, relocates unlocked straddling initial feeder, and passes verify" {
  let s : @shift.Shift = {
    slots: 8,
    blocked: [],
    feeders: [
      { id: "R1", width: 1, starts: [], load: 2, unload: 1, locked: false, },
      {
        id: "USBC",
        width: 3,
        starts: [3, 6],
        load: 8,
        unload: 5,
        locked: false,
      },
      {
        id: "MCU",
        width: 2,
        starts: [3, 4, 5],
        load: 6,
        unload: 4,
        locked: false,
      },
      { id: "CAL", width: 1, starts: [1], load: 9, unload: 9, locked: true, },
    ],
    // USBC initially at slot 3 covers [3..5], straddling Left Cart (1..4) and Right Cart (5..8)!
    initial: [2, 3, 0, 1],
    jobs: [
      { id: "j1", need: ["R1", "USBC"], },
      { id: "j2", need: ["R1", "MCU", "USBC"], },
    ],
  }
  let res = @shift.plan_bank_split(s, 4)
  assert_eq(res.status, "optimal")
  assert_eq(res.left_slots, 4)
  assert_eq(res.right_slots, 4)
  let plan = res.plan.unwrap()
  // Plan must verify directly against the original Shift `s`!
  assert_eq(@shift.verify(s, plan).cost, res.split_cost)
  assert_true(res.static_left_feeders.contains("CAL"))
  assert_true(res.static_left_feeders.contains("R1"))
  assert_eq(res.left_cost + res.right_cost, plan.cost)

  // Verify no feeder straddles slot 4 | slot 5 in any step
  for st in plan.steps {
    for i, p in st.positions {
      if p > 0 {
        let end_slot = p + s.feeders[i].width - 1
        assert_false(p <= 4 && end_slot > 4)
      }
    }
  }
}

///|
test "plan_bank_split checks closed-interval endpoints 1..slots-1 and detects locked or wide infeasibility" {
  let s : @shift.Shift = {
    slots: 4,
    blocked: [],
    feeders: [
      { id: "NARROW", width: 1, starts: [], load: 2, unload: 1, locked: false, },
      { id: "WIDE3", width: 3, starts: [], load: 5, unload: 3, locked: false, },
    ],
    initial: [0, 0],
    jobs: [{ id: "j1", need: ["NARROW", "WIDE3"], }],
  }
  // Endpoint left_slots = 1 (Cart A = 1, Cart B = 2..4 -> WIDE3 fits at [2..4], NARROW at [1])
  let ep1 = @shift.plan_bank_split(s, 1)
  assert_eq(ep1.status, "optimal")
  assert_eq(@shift.verify(s, ep1.plan.unwrap()).cost, ep1.split_cost)

  // Endpoint left_slots = 3 (Cart A = 1..3, Cart B = 4 -> WIDE3 fits at [1..3], NARROW at [4])
  let ep3 = @shift.plan_bank_split(s, 3)
  assert_eq(ep3.status, "optimal")
  assert_eq(@shift.verify(s, ep3.plan.unwrap()).cost, ep3.split_cost)

  // Midpoint left_slots = 2 (Cart A = 1..2, Cart B = 3..4 -> WIDE3 of width 3 cannot fit without straddling!)
  let mid2 = @shift.plan_bank_split(s, 2)
  assert_eq(mid2.status, "infeasible")
  assert_true(mid2.plan is None)

  // Out-of-range left_slots = 0 and left_slots = 4 must raise InputError
  for bad in [0, 4, -1, 5] {
    let ok = try {
      ignore(@shift.plan_bank_split(s, bad))
      true
    } catch {
      _ => false
    }
    assert_false(ok)
  }

  // Locked feeder straddling boundary -> infeasible
  let locked_straddle : @shift.Shift = {
    slots: 4,
    blocked: [],
    feeders: [
      { id: "LOCK2", width: 2, starts: [2], load: 5, unload: 5, locked: true, },
    ],
    initial: [2],
    jobs: [{ id: "j1", need: ["LOCK2"], }],
  }
  assert_eq(@shift.plan_bank_split(locked_straddle, 2).status, "infeasible")
}

///|
test "plan_reel_splices computes exact trigger boards, multi-reel splices, closed-interval endpoints, and 64-bit totals" {
  let s : @shift.Shift = {
    slots: 4,
    blocked: [],
    feeders: [
      { id: "R0402", width: 1, starts: [], load: 2, unload: 1, locked: false, },
      { id: "IC", width: 2, starts: [], load: 5, unload: 3, locked: false, },
    ],
    initial: [1, 2],
    jobs: [
      { id: "batch-a", need: ["R0402", "IC"], },
      { id: "batch-b", need: ["R0402", "IC"], },
    ],
  }
  let plan = @shift.solve(s).plan.unwrap()
  assert_eq(plan.cost, 0)

  // R0402 starts with 0 parts (closed-interval lower endpoint `initial_remaining = 0`):
  // immediately triggers on board 1 of step 1!
  // IC starts at exact full capacity (`initial_remaining = capacity = 100`):
  // batch-a uses 100 * 1 = 100 -> exact 0 remaining WITHOUT splicing in batch-a!
  // batch-b uses 100000 * 10000 = 1,000,000,000 parts (exceeds Int32 if multiplied carelessly across steps) with capacity 1,000,000!
  let reels : Array[@shift.ReelSpec] = [
    { feeder: "R0402", capacity: 500, initial_remaining: 0, splice_weight: 3, },
    {
      feeder: "IC",
      capacity: 1000000,
      initial_remaining: 100,
      splice_weight: 10,
    },
  ]
  let demands : Array[@shift.JobDemand] = [
    {
      job: "batch-a",
      boards: 100,
      placements: [
        { feeder: "R0402", per_board: 6, },
        { feeder: "IC", per_board: 1, },
      ],
    },
    {
      job: "batch-b",
      boards: 100000,
      placements: [
        { feeder: "R0402", per_board: 1, },
        { feeder: "IC", per_board: 10000, },
      ],
    },
  ]

  let rep = @shift.plan_reel_splices(s, plan, reels, demands)
  // batch-a R0402: needs 600, rem 0 -> trigger_board = 1, splices = ceil(600/500) = 2, rem = 400
  // batch-a IC: needs 100, rem 100 -> 0 splices! rem = 0
  // batch-b R0402: needs 100000, rem 400 -> trigger_board = 401, deficit = 99600, splices = ceil(99600/500) = 200, rem = 400
  // batch-b IC: needs 1,000,000,000, rem 0 -> trigger_board = 1, splices = 1000, rem = 0
  assert_eq(rep.events.length(), 3)
  assert_eq(rep.events[0].step, 1)
  assert_eq(rep.events[0].feeder, "R0402")
  assert_eq(rep.events[0].trigger_board, 1)
  assert_eq(rep.events[0].splices_in_job, 2)
  assert_eq(rep.events[0].remaining_after_job, 400)

  assert_eq(rep.events[1].step, 2)
  assert_eq(rep.events[1].feeder, "R0402")
  assert_eq(rep.events[1].trigger_board, 401)
  assert_eq(rep.events[1].splices_in_job, 200)
  assert_eq(rep.events[1].remaining_after_job, 400)

  assert_eq(rep.events[2].step, 2)
  assert_eq(rep.events[2].feeder, "IC")
  assert_eq(rep.events[2].trigger_board, 1)
  assert_eq(rep.events[2].splices_in_job, 1000)
  assert_eq(rep.events[2].remaining_after_job, 0)

  assert_eq(rep.total_splices, 1202)
  assert_eq(rep.total_splice_cost, 202 * 3 + 1000 * 10)
  assert_eq(rep.total_placements, 1000100700L)
}

///|
test "decode_reel_input and run_benchmark_suite enforce strict RFC 8259 validation and determinism" {
  let raw =
    #|{
    #|  "schema": 1,
    #|  "reels": [
    #|    {"feeder": "R1", "capacity": 1000, "initial_remaining": 250, "splice_weight": 4}
    #|  ],
    #|  "demands": [
    #|    {"job": "J1", "boards": 20, "placements": [{"feeder": "R1", "per_board": 15}]}
    #|  ]
    #|}
  let (reels, demands) = @shift.decode_reel_input(raw)
  assert_eq(reels.length(), 1)
  assert_eq(reels[0].capacity, 1000)
  assert_eq(demands.length(), 1)
  assert_eq(demands[0].placements[0].per_board, 15)

  let dup_key =
    #|{"schema": 1, "schema": 1, "reels": [], "demands": []}
  let float_cap =
    #|{"schema": 1, "reels": [{"feeder": "R1", "capacity": 10.5, "initial_remaining": 5, "splice_weight": 1}], "demands": []}
  for bad in [dup_key, float_cap] {
    let ok = try {
      ignore(@shift.decode_reel_input(bad))
      true
    } catch {
      _ => false
    }
    assert_false(ok)
  }

  let b1 = @shift.run_benchmark_suite(iterations=2)
  let b2 = @shift.run_benchmark_suite(iterations=2)
  assert_eq(b1.to_json(), b2.to_json())
  assert_eq(b1.total_verifications, 10)
}
