///|
test "recompute both plans" {
  let s = sample()
  assert_eq(verify(s, solve(s).plan.unwrap()).cost, Some(6))
  assert_eq(verify(s, greedy(s)).cost, Some(11))
}

///|
test "sequence skips the mandatory unloading" {
  let s = sample()
  let p = greedy(s)
  let step = p.steps[1]
  p.steps[1] = { ..step, actions: step.actions[1:].to_owned(), }
  let f = verify(s, p).finding.unwrap()
  assert_eq(f.step, 2)
  // Find the first invalid operation in the modified change sheet.
  assert_eq(f.action, 1)
  assert_true(["occupied_slot", "already_mounted"].contains(f.code))
}

///|
test "replay rejects a fabricated total or position" {
  let s = sample()
  let p = solve(s).plan.unwrap()
  assert_eq(
    verify(s, { ..p, cost: p.cost - 1, }).finding.unwrap().code,
    "total_cost",
  )
  p.steps[0].positions[0] = 1
  assert_eq(verify(s, p).finding.unwrap().code, "positions")
}

///|
test "replay rejects modifications to a locked rack" {
  let s = sample()
  s.initial[0] = 3
  s.feeders[0] = { ..s.feeders[0], locked: true, }
  let p = solve(s).plan.unwrap()
  let step = p.steps[0]
  p.steps[0] = { ..step, actions: [{ kind: "unload", feeder: "A", slot: 3, }], }
  assert_eq(verify(s, p).finding.unwrap().code, "locked_feeder")
}

///|
test "replay requires each job" {
  let s = sample()
  let p = solve(s).plan.unwrap()
  p.steps[0] = { ..p.steps[0], actions: [], positions: [0, 0], cost: 0, }
  assert_eq(verify(s, p).finding.unwrap().code, "missing_required")
}

///|
test "replay counts extra legal operations" {
  let s = sample()
  let p = solve(s).plan.unwrap()
  p.steps[0] = {
    ..p.steps[0],
    actions: [
      { kind: "load", feeder: "A", slot: 1, },
      { kind: "unload", feeder: "A", slot: 1, },
      ..p.steps[0].actions,
    ],
    cost: 8,
  }
  assert_eq(verify(s, { ..p, cost: 11, }).cost, Some(11))
}
