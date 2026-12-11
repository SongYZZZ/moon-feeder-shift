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
