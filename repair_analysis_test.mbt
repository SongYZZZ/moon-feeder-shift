///|
fn repair_fixture_shift() -> @shift.Shift {
  {
    slots: 6,
    blocked: [],
    feeders: [
      { id: "R10K", width: 1, starts: [], load: 2, unload: 1, locked: false, },
      { id: "C100N", width: 1, starts: [], load: 2, unload: 1, locked: false, },
      {
        id: "USBC",
        width: 2,
        starts: [2, 4],
        load: 6,
        unload: 3,
        locked: false,
      },
      { id: "FLASH", width: 1, starts: [], load: 3, unload: 2, locked: false, },
      { id: "CAL", width: 1, starts: [6], load: 9, unload: 9, locked: true, },
    ],
    initial: [1, 0, 2, 0, 6],
    jobs: [
      { id: "j1", need: ["R10K", "USBC"], },
      { id: "j2", need: ["R10K", "C100N"], },
      { id: "j3", need: ["R10K", "USBC", "FLASH"], },
      { id: "j4", need: ["C100N", "USBC"], },
    ],
  }
}

///|
test "repair_plan preserves prefix steps, evicts jammed wide feeder, and produces verify-clean plan" {
  let s = repair_fixture_shift()
  let base = @shift.solve(s).plan.unwrap()
  // Slot 3 is the second half of USBC[2..3]; jamming slot 3 before step 3 forces USBC -> [4..5]
  let rep = @shift.repair_plan(s, base, 3, [3])
  assert_eq(rep.status, "optimal")
  assert_eq(rep.evicted_feeders, ["USBC"])
  let rplan = rep.plan.unwrap()
  assert_eq(rplan.steps[0].to_json(), base.steps[0].to_json())
  assert_eq(rplan.steps[1].to_json(), base.steps[1].to_json())
  assert_eq(@shift.verify(s, rplan).cost, rep.repaired_cost)
  assert_eq(rep.delta_cost, Some(rplan.cost - base.cost))

  // Verify slot 3 is never covered by any feeder in steps 3..4
  for t in 2..<4 {
    for i, p in rplan.steps[t].positions {
      if p > 0 {
        let w = s.feeders[i].width
        assert_false(3 >= p && 3 < p + w)
      }
    }
  }
}

///|
test "repair_plan handles step-1 initial fault, locked-feeder fault infeasibility, and invalid inputs" {
  let s = repair_fixture_shift()
  let base = @shift.solve(s).plan.unwrap()

  // Jamming slot 1 at step 1 evicts preloaded R10K from slot 1 and reloads it elsewhere
  let rep1 = @shift.repair_plan(s, base, 1, [1])
  assert_eq(rep1.status, "optimal")
  assert_eq(rep1.evicted_feeders, ["R10K"])
  assert_eq(@shift.verify(s, rep1.plan.unwrap()).cost, rep1.repaired_cost)

  // Jamming slot 6 hits locked feeder CAL -> must cleanly return infeasible
  let locked_hit = @shift.repair_plan(s, base, 2, [6])
  assert_eq(locked_hit.status, "infeasible")
  assert_eq(locked_hit.evicted_feeders, ["CAL"])
  assert_true(locked_hit.plan is None)

  // Jamming both 2 and 4 makes USBC (starts=[2,4]) unplaceable for step 3 -> infeasible
  let no_room = @shift.repair_plan(s, base, 3, [2, 4])
  assert_eq(no_room.status, "infeasible")

  // Invalid from_step, duplicate newly_blocked, out-of-range slot, invalid baseline plan
  for bad_call in [(0, [2]), (5, [2]), (2, [0]), (2, [7]), (2, [2, 2])] {
    let ok = try {
      ignore(@shift.repair_plan(s, base, bad_call.0, bad_call.1))
      true
    } catch {
      _ => false
    }
    assert_false(ok)
  }

  let forged_plan = { ..base, cost: base.cost + 99, }
  let forged_ok = try {
    ignore(@shift.repair_plan(s, forged_plan, 2, [2]))
    true
  } catch {
    _ => false
  }
  assert_false(forged_ok)
}

///|
test "cluster_families partitions shift into minimum contiguous zero-internal-changeover families" {
  let s : @shift.Shift = {
    slots: 4,
    blocked: [],
    feeders: [
      { id: "R1", width: 1, starts: [], load: 2, unload: 1, locked: false, },
      { id: "C1", width: 1, starts: [], load: 2, unload: 1, locked: false, },
      { id: "U1", width: 2, starts: [], load: 5, unload: 3, locked: false, },
      { id: "U2", width: 2, starts: [], load: 5, unload: 3, locked: false, },
      { id: "U3", width: 3, starts: [], load: 7, unload: 4, locked: false, },
    ],
    initial: [0, 0, 0, 0, 0],
    jobs: [
      { id: "fam1-a", need: ["R1", "U1"], },
      { id: "fam1-b", need: ["C1", "U1"], },
      { id: "fam1-c", need: ["R1", "C1", "U1"], },
      { id: "fam2-a", need: ["R1", "U2"], },
      { id: "fam2-b", need: ["C1", "U2"], },
      { id: "fam3-only", need: ["R1", "U3"], },
    ],
  }
  let out = @shift.cluster_families(s)
  assert_eq(out.status, "optimal")
  assert_eq(out.family_count, 3)
  assert_eq(out.families[0].jobs, ["fam1-a", "fam1-b", "fam1-c"])
  assert_eq(out.families[1].jobs, ["fam2-a", "fam2-b"])
  assert_eq(out.families[2].jobs, ["fam3-only"])

  let plan = out.plan.unwrap()
  assert_eq(@shift.verify(s, plan).cost, out.total_cost)
  // Internal family steps (indices 1, 2, 4) must have zero actions and zero cost
  assert_true(plan.steps[1].actions.is_empty() && plan.steps[1].cost == 0)
  assert_true(plan.steps[2].actions.is_empty() && plan.steps[2].cost == 0)
  assert_true(plan.steps[4].actions.is_empty() && plan.steps[4].cost == 0)
}

///|
test "audit_plan, compare_plans, and render_rack_ascii verify slot conservation, savings, and ASCII layout" {
  let s = repair_fixture_shift()
  let opt_plan = @shift.solve(s).plan.unwrap()
  let greedy_plan = @shift.greedy(s)
  let audit = @shift.audit_plan(s, opt_plan)

  assert_eq(audit.total_cost, opt_plan.cost)
  assert_true(audit.retention_savings > 0)
  assert_eq(audit.no_retain_cost - audit.total_cost, audit.retention_savings)

  let mut churn_sum = 0
  for fc in audit.feeder_churn {
    churn_sum += fc.cost
  }
  assert_eq(churn_sum, opt_plan.cost)

  for st in audit.steps {
    assert_eq(
      s.blocked.length() + st.active_slots + st.idle_slots + st.free_slots,
      s.slots,
    )
  }

  let cmp = @shift.compare_plans(s, greedy_plan, opt_plan)
  assert_eq(cmp.saved_cost, greedy_plan.cost - opt_plan.cost)
  assert_true(cmp.saved_cost >= 0)

  let diagram = @shift.render_rack_ascii(
    { ..s, blocked: [5], },
    @shift.solve({ ..s, blocked: [5], }).plan.unwrap(),
  )
  assert_true(diagram.contains("Rack Map"))
  assert_true(diagram.contains("#####"))
  assert_true(diagram.contains("(CAL)"))
  assert_true(diagram.contains("[R10]"))
  assert_true(audit.to_json().stringify().contains("retention_savings"))
  assert_true(cmp.to_json().stringify().contains("saved_cost"))
}
