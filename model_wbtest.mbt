///|
fn sample() -> Shift {
  let a : Feeder = {
    id: "A",
    width: 1,
    starts: [],
    load: 3,
    unload: 2,
    locked: false,
  }
  {
    slots: 3,
    blocked: [],
    feeders: [a, { ..a, id: "B", width: 2, starts: [1], }],
    initial: [0, 0],
    jobs: [{ id: "one", need: ["A"], }, { id: "two", need: ["A", "B"], }],
  }
}

///|
test "validate fixture" {
  validate(sample())
}

///|
test "initial collision" {
  assert_true(
    (Some(validate({ ..sample(), initial: [2, 1], })) catch { _ => None })
    is None,
  )
}

///|
test "locked feeder must exist" {
  let s = sample()
  s.feeders[0] = { ..s.feeders[0], locked: true, }
  assert_true((Some(validate(s)) catch { _ => None }) is None)
}
