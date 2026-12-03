///|
test "look ahead avoids the wide feeder conflict" {
  let p = solve(sample()).plan.unwrap()
  assert_eq(p.cost, 6)
  assert_true(p.steps[0].positions == [3, 0])
}

///|
test "limit does not certify infeasibility" {
  let r = solve(sample(), budget=2)
  assert_eq(r.status, "limit")
  assert_true(r.plan is None)
}

///|
test "infeasible points to failed job" {
  let r = solve({ ..sample(), blocked: [3], })
  assert_eq(r.status, "infeasible")
  assert_eq(r.job, "two")
}

///|
test "exact budget boundary" {
  let r = solve(sample())
  assert_eq(solve(sample(), budget=r.probes + r.edges).status, "optimal")
  assert_eq(solve(sample(), budget=r.probes + r.edges - 1).status, "limit")
}
