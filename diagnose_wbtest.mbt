///|
test "joint conflict with individually valid feeders" {
  let s = sample()
  s.feeders[0] = { ..s.feeders[0], starts: [2], }
  let d = diagnose(s, 1)
  assert_eq(d.status, "infeasible")
  assert_true(d.minimal)
  assert_true(d.conflict == ["A", "B"])
}

///|
test "drop a requirement that does not contribute to the conflict" {
  let s = sample()
  let d = diagnose({ ..s, blocked: [1], }, 1)
  assert_eq(d.status, "infeasible")
  assert_true(d.minimal)
  assert_true(d.conflict == ["B"])
}

///|
test "budget exhaustion does not masquerade as a proof" {
  let s = sample()
  assert_eq(diagnose(s, 1, budget=1).status, "limit")
  s.feeders[0] = { ..s.feeders[0], starts: [2], }
  let d = diagnose(s, 1, budget=2)
  assert_eq(d.status, "infeasible")
  assert_false(d.minimal)
  assert_true(d.conflict == ["A", "B"])
}

///|
test "feasibility probe stops after its first witness" {
  let d = diagnose(sample(), 0, budget=1)
  assert_eq(d.status, "feasible")
  assert_eq(d.probes, 1)
}
