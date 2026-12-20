///|
fn at_last_slot() -> @shift.Shift {
  {
    slots: 64,
    blocked: [1],
    feeders: [
      {
        id: "wide",
        width: 2,
        starts: [63],
        load: 100000,
        unload: 100000,
        locked: false,
      },
    ],
    initial: [0],
    jobs: [{ id: "job", need: ["wide"], }],
  }
}

///|
test "public API accepts a multi-slot feeder ending at slot 64" {
  let s = at_last_slot()
  @shift.validate(s)
  assert_eq(@shift.arrangements(s, 0), [[63]])
  let planned = @shift.solve(s).plan.unwrap()
  assert_eq(planned.steps[0].positions, [63])
  let decoded = @shift.decode_plan(@shift.encode_plan(planned).stringify())
  assert_eq(@shift.verify(s, decoded).cost, Some(100000))
  assert_eq(@shift.quick(s).plan.unwrap().cost, 100000)
  assert_eq(@shift.greedy(s).cost, 100000)
  assert_eq(@shift.greedy_outcome(s).status, "feasible")
  assert_eq(@shift.diagnose(s, 0).status, "feasible")
}

///|
test "public API rejects the first start exceeding the rack" {
  let s = at_last_slot()
  let wrong = { ..s.feeders[0], starts: [64], }
  let failure = try {
    @shift.validate({ ..s, feeders: [wrong], })
    false
  } catch {
    _ => true
  }
  assert_true(failure)
  let plan = @shift.solve(s).plan.unwrap()
  let step = plan.steps[0]
  let forged = { ..step, actions: [{ ..step.actions[0], slot: 64, }], }
  assert_eq(
    @shift.verify(s, { ..plan, steps: [forged], }).finding.unwrap().code,
    "illegal_start",
  )
}

///|
test "strict input accepts the valid lower endpoint and rejects malformed boundaries" {
  let one =
    #|{"schema":1,"slots":1,"blocked":[],"feeders":[{"id":"f","width":1,"starts":[1],"load":1,"unload":1,"locked":false}],"initial":[0],"jobs":[{"id":"j","need":["f"]}]}
  let s = @shift.decode_shift(one)
  assert_eq(@shift.arrangements(s, 0), [[1]])
  for
    text in [
      "",
      "{",
      one.replace(old="\"slots\":1", new="\"slots\":0"),
      one.replace(old="\"slots\":1", new="\"slots\":65"),
      one.replace(old="\"slots\":1", new="\"slots\":2147483648"),
      one.replace(old="\"slots\":1", new="\"slots\":1,\"slots\":1"),
      one.replace(old="\"need\":[\"f\"]", new="\"need\":[\"f\",\"f\"]"),
    ] {
    let result = Some(@shift.decode_shift(text)) catch { _ => None }
    assert_true(result is None)
  }
}

///|
test "greedy reports proven infeasibility and catalog limits separately" {
  let s = at_last_slot()
  let impossible = { ..s, blocked: [64], }
  let rejected = @shift.greedy_outcome(impossible)
  assert_eq(rejected.status, "infeasible")
  assert_eq(rejected.job, "job")
  assert_true(rejected.plan is None)
  let feeders : Array[@shift.Feeder] = Array::makei(8, index => {
    id: "f" + index.to_string(),
    width: 1,
    starts: [],
    load: 1,
    unload: 1,
    locked: false,
  })
  let dense : @shift.Shift = {
    slots: 8,
    blocked: [],
    feeders,
    initial: Array::make(8, 0),
    jobs: [{ id: "dense", need: feeders.map(f => f.id), }],
  }
  assert_eq(@shift.greedy_outcome(dense).status, "limit")
  assert_eq(@shift.quick(dense).status, "feasible")
}

///|
test "budget and job index closed-interval endpoints across public planners" {
  let s = at_last_slot()
  assert_eq(@shift.solve(s, budget=1).status, "limit")
  assert_eq(@shift.solve(s, budget=2000000).status, "optimal")
  assert_eq(@shift.quick(s, budget=1).status, "feasible")
  assert_eq(@shift.quick(s, budget=2000000).status, "feasible")
  assert_eq(@shift.diagnose(s, 0, budget=1).status, "feasible")
  assert_eq(@shift.diagnose(s, 0, budget=2000000).status, "feasible")
  for bad_budget in [0, -1, 2000001] {
    let solve_err = Some(@shift.solve(s, budget=bad_budget)) catch { _ => None }
    let quick_err = Some(@shift.quick(s, budget=bad_budget)) catch { _ => None }
    let diag_err = Some(@shift.diagnose(s, 0, budget=bad_budget)) catch {
      _ => None
    }
    assert_true(solve_err is None && quick_err is None && diag_err is None)
  }
  for bad_job in [-1, 1] {
    let arr_err = Some(@shift.arrangements(s, bad_job)) catch { _ => None }
    let diag_err = Some(@shift.diagnose(s, bad_job)) catch { _ => None }
    assert_true(arr_err is None && diag_err is None)
  }
}

///|
test "identifier length closed-interval 1..48 and weight endpoints 1..100000" {
  let id48 = "A23456789012345678901234567890123456789012345678"
  let id49 = id48 + "9"
  let base = at_last_slot()
  let ok_f = { ..base.feeders[0], id: id48, load: 1, unload: 100000, }
  let ok_s = { ..base, feeders: [ok_f], jobs: [{ id: "x", need: [id48], }], }
  @shift.validate(ok_s)
  for
    bad_s in [
      {
        ..ok_s,
        feeders: [{ ..ok_f, id: "", }],
        jobs: [{ id: "x", need: [""], }],
      },
      {
        ..ok_s,
        feeders: [{ ..ok_f, id: id49, }],
        jobs: [{ id: "x", need: [id49], }],
      },
      { ..ok_s, feeders: [{ ..ok_f, load: 0, }], },
      { ..ok_s, feeders: [{ ..ok_f, load: 100001, }], },
      { ..ok_s, feeders: [{ ..ok_f, unload: 0, }], },
      { ..ok_s, feeders: [{ ..ok_f, unload: 100001, }], },
    ] {
    let res = Some(@shift.validate(bad_s)) catch { _ => None }
    assert_true(res is None)
  }
}

///|
test "maximum scale 64 slots 32 feeders 64 jobs solves and replays cleanly" {
  let feeders : Array[@shift.Feeder] = Array::makei(32, i => {
    id: "F" + i.to_string(),
    width: 4,
    starts: [1 + 4 * (i % 16)],
    load: 100000,
    unload: 100000,
    locked: false,
  })
  let jobs : Array[@shift.Job] = Array::makei(64, j => {
    let base = 16 * (j % 2)
    {
      id: "J" + j.to_string(),
      need: Array::makei(16, k => "F" + (base + k).to_string()),
    }
  })
  let s : @shift.Shift = {
    slots: 64,
    blocked: [],
    feeders,
    initial: Array::make(32, 0),
    jobs,
  }
  let out = @shift.solve(s)
  assert_eq(out.status, "optimal")
  let plan = out.plan.unwrap()
  assert_eq(plan.cost, 203200000)
  let roundtrip = @shift.decode_plan(@shift.encode_plan(plan).stringify())
  assert_eq(@shift.verify(s, roundtrip).cost, Some(203200000))
}

///|
test "verify covers remaining distinct failure codes and 64-action step boundary" {
  let s : @shift.Shift = {
    slots: 4,
    blocked: [4],
    feeders: [
      { id: "A", width: 1, starts: [1, 2], load: 2, unload: 1, locked: false, },
    ],
    initial: [0],
    jobs: [{ id: "j1", need: ["A"], }],
  }
  let ok_plan = @shift.solve(s).plan.unwrap()
  assert_eq(
    @shift.verify(s, { ..ok_plan, steps: [], }).finding.unwrap().code,
    "step_count",
  )
  let st = ok_plan.steps[0]
  assert_eq(
    @shift.verify(s, { ..ok_plan, steps: [{ ..st, job: "other", }], }).finding.unwrap().code,
    "job_order",
  )
  assert_eq(
    @shift.verify(s, {
      ..ok_plan,
      steps: [{ ..st, actions: [{ kind: "load", feeder: "NOPE", slot: 1, }], }],
    }).finding.unwrap().code,
    "unknown_feeder",
  )
  assert_eq(
    @shift.verify(s, {
      ..ok_plan,
      steps: [{ ..st, actions: [{ kind: "unload", feeder: "A", slot: 1, }], }],
    }).finding.unwrap().code,
    "wrong_unload_slot",
  )
  assert_eq(
    @shift.verify(s, {
      ..ok_plan,
      steps: [
        {
          ..st,
          actions: [
            { kind: "load", feeder: "A", slot: 1, },
            { kind: "load", feeder: "A", slot: 2, },
          ],
        },
      ],
    }).finding.unwrap().code,
    "already_mounted",
  )
  assert_eq(
    @shift.verify(s, {
      ..ok_plan,
      steps: [{ ..st, actions: [{ kind: "swap", feeder: "A", slot: 1, }], }],
    }).finding.unwrap().code,
    "action_kind",
  )
  assert_eq(
    @shift.verify(s, { ..ok_plan, steps: [{ ..st, cost: 99, }], }).finding.unwrap().code,
    "step_cost",
  )
  let ops65 : Array[@shift.Action] = Array::makei(65, k => {
    if k % 2 == 0 {
      { kind: "load", feeder: "A", slot: 1, }
    } else {
      { kind: "unload", feeder: "A", slot: 1, }
    }
  })
  assert_eq(
    @shift.verify(s, { ..ok_plan, steps: [{ ..st, actions: ops65, }], }).finding.unwrap().code,
    "action_count",
  )
}
