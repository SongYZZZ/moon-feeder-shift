///|
test "dense case exceeds exact catalog but quick plan replays" {
  let feeders = Array::makei(20, i => {
    id: "feeder" + i.to_string(),
    width: 1,
    starts: [],
    load: 4,
    unload: 3,
    locked: false,
  })
  let s : Shift = {
    slots: 32,
    blocked: [10],
    feeders,
    initial: Array::make(20, 0),
    jobs: [{ id: "job", need: feeders.map(f => f.id), }],
  }
  assert_eq(solve(s).status, "limit")
  let result = quick(s)
  assert_eq(result.status, "feasible")
  assert_eq(verify(s, result.plan.unwrap()).cost, Some(80))
}

///|
test "quick keeps an eligible existing position" {
  let s = sample()
  s.initial[0] = 3
  let p = quick(s).plan.unwrap()
  assert_eq(p.cost, 3)
  assert_true(p.steps[0].actions.is_empty())
}

///|
test "quick searches through conflicts and reports its bounds" {
  let s = sample()
  assert_eq(quick(s, budget=1).status, "limit")
  assert_eq(quick({ ..s, blocked: [3], }).status, "infeasible")
}
