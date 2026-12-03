///|
test "local tie leads to an extra unload and load" {
  let g = greedy(sample())
  assert_eq(g.cost, 11)
  assert_eq(g.steps[1].actions[0].kind, "unload")
}

///|
test "leave idle material in place" {
  let s = sample()
  s.initial[1] = 1
  let g = greedy(s)
  assert_eq(g.cost, 3)
  assert_true(g.steps[1].actions.is_empty())
}

///|
test "swap clears rack before loading" {
  let s = sample()
  let step = change(s, s.jobs[0], [1, 2], [3, 1])
  assert_true(
    step.actions.map(a => a.kind) == ["unload", "unload", "load", "load"],
  )
}
