///|
test "forced wide position" {
  assert_true(arrangements(sample(), 1) == [[3, 1]])
}

///|
test "blocked end makes job impossible" {
  assert_true(arrangements({ ..sample(), blocked: [3], }, 1).is_empty())
}

///|
test "lock consumes both slots" {
  let s = sample()
  s.feeders[1] = { ..s.feeders[1], locked: true, }
  s.initial[1] = 1
  assert_true(arrangements(s, 0) == [[3, 1]])
}

///|
test "probe cap distinguishes partial enumeration" {
  let s = sample()
  assert_true(patterns(s, s.jobs[0], 1).limited)
}
