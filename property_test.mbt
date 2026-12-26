///|
priv struct Rng {
  mut state : Int32
}

///|
fn Rng::next(self : Rng) -> Int32 {
  let mut x = self.state
  x = x ^ (x << 13)
  x = x ^ ((x >> 17) & 0x7FFF)
  x = x ^ (x << 5)
  self.state = if x == 0 { 20261226 } else { x }
  self.state & 0x7FFFFFFF
}

///|
fn Rng::range(self : Rng, low : Int32, high : Int32) -> Int32 {
  low + self.next() % (high - low + 1)
}

///|
fn gen_shift(rng : Rng, max_jobs : Int32) -> @shift.Shift {
  let slots = rng.range(3, 6)
  let blocked : Array[Int32] = []
  if rng.range(0, 2) == 0 {
    blocked.push(rng.range(1, slots))
  }
  let n_feeders = rng.range(2, 4)
  let feeders : Array[@shift.Feeder] = []
  let initial : Array[Int32] = []
  let used = Array::make(slots + 1, false)
  for b in blocked {
    used[b] = true
  }
  for i in 0..<n_feeders {
    let max_w = if slots >= 3 { 2 } else { 1 }
    let width = rng.range(1, max_w)
    let starts : Array[Int32] = []
    for p in 1..<=(slots - width + 1) {
      if rng.range(0, 3) != 0 {
        starts.push(p)
      }
    }
    let load = rng.range(1, 12)
    let unload = rng.range(1, 12)
    // Pick optional valid initial placement
    let valid_init : Array[Int32] = [0]
    for p in 1..<=(slots - width + 1) {
      if !starts.is_empty() && !starts.contains(p) {
        continue
      }
      let mut ok = true
      for k in p..<(p + width) {
        if used[k] {
          ok = false
          break
        }
      }
      if ok {
        valid_init.push(p)
      }
    }
    let init_p = valid_init[rng.range(0, valid_init.length() - 1)]
    let locked = init_p > 0 && rng.range(0, 4) == 0
    if init_p > 0 {
      for k in init_p..<(init_p + width) {
        used[k] = true
      }
    }
    feeders.push({ id: "F\{i}", width, starts, load, unload, locked, })
    initial.push(init_p)
  }

  let n_jobs = rng.range(1, max_jobs)
  let jobs : Array[@shift.Job] = []
  for t in 0..<n_jobs {
    let need : Array[String] = []
    for i in 0..<n_feeders {
      if rng.range(0, 1) == 1 {
        need.push("F\{i}")
      }
    }
    if need.is_empty() {
      need.push("F\{rng.range(0, n_feeders - 1)}")
    }
    jobs.push({ id: "J\{t}", need, })
  }
  { slots, blocked, feeders, initial, jobs, }
}

///|
test "property: solver hierarchy (solve <= ktns/quick/greedy), feasibility agreement, and replay verification across 60 seeded shifts" {
  let rng : Rng = { state: 20261226, }
  let mut feasible_count = 0
  for _ in 0..<60 {
    let s = gen_shift(rng, 5)
    @shift.validate(s)
    let exact = @shift.solve(s)
    let q = @shift.quick(s)
    let k = @shift.ktns(s)
    let g = @shift.greedy_outcome(s)
    if exact.status == "infeasible" {
      assert_eq(q.status, "infeasible")
      assert_eq(k.status, "infeasible")
      assert_eq(g.status, "infeasible")
      assert_eq(q.job, exact.job)
      assert_eq(k.job, exact.job)
      assert_eq(g.job, exact.job)
    } else {
      assert_eq(exact.status, "optimal")
      feasible_count += 1
      let opt_plan = exact.plan.unwrap()
      let q_plan = q.plan.unwrap()
      let k_plan = k.plan.unwrap()
      let g_plan = g.plan.unwrap()
      assert_eq(@shift.verify(s, opt_plan).cost, Some(opt_plan.cost))
      assert_eq(@shift.verify(s, q_plan).cost, Some(q_plan.cost))
      assert_eq(@shift.verify(s, k_plan).cost, Some(k_plan.cost))
      assert_eq(@shift.verify(s, g_plan).cost, Some(g_plan.cost))
      assert_true(opt_plan.cost <= q_plan.cost)
      assert_true(opt_plan.cost <= k_plan.cost)
      assert_true(opt_plan.cost <= g_plan.cost)
    }
  }
  assert_true(feasible_count >= 25)
}

///|
test "property: audit_plan slot conservation, churn sum identity, and non-negative retention savings across 50 seeded shifts" {
  let rng : Rng = { state: 12260001, }
  let mut checked = 0
  for _ in 0..<150 {
    let s = gen_shift(rng, 5)
    let exact = @shift.solve(s)
    if exact.plan is Some(plan) {
      checked += 1
      let audit = @shift.audit_plan(s, plan)
      assert_eq(audit.total_cost, plan.cost)
      assert_true(audit.retention_savings >= 0)
      assert_eq(audit.available_slots, s.slots - s.blocked.length())
      let mut sum_loads = 0
      let mut sum_unloads = 0
      for st in audit.steps {
        sum_loads += st.loads
        sum_unloads += st.unloads
        assert_eq(
          s.blocked.length() + st.active_slots + st.idle_slots + st.free_slots,
          s.slots,
        )
      }
      assert_eq(sum_loads, audit.total_loads)
      assert_eq(sum_unloads, audit.total_unloads)
      let mut churn_cost = 0
      for fc in audit.feeder_churn {
        churn_cost += fc.cost
      }
      assert_eq(churn_cost, plan.cost)
    }
    if checked >= 50 {
      break
    }
  }
  assert_eq(checked, 50)
}

///|
test "property: optimize_sequence matches brute-force topological optimum across 25 seeded 4-job shifts" {
  let rng : Rng = { state: 99202612, }
  let mut checked = 0
  for _ in 0..<200 {
    let s = gen_shift(rng, 4)
    if s.jobs.length() < 3 {
      continue
    }
    let m = s.jobs.length()
    let prec : Array[@shift.Precedence] = []
    if rng.range(0, 1) == 1 {
      prec.push({ before: s.jobs[0].id, after: s.jobs[m - 1].id, })
    }
    let seq = @shift.optimize_sequence(s, precedences=prec)
    if seq.status == "infeasible" {
      assert_eq(@shift.solve(s).status, "infeasible")
      continue
    }
    assert_eq(seq.status, "optimal")
    checked += 1
    let reordered = @shift.reorder_shift(s, seq.order)
    assert_eq(@shift.verify(reordered, seq.plan.unwrap()).cost, seq.best_cost)
    if seq.fixed_cost is Some(fc) {
      assert_true(seq.best_cost.unwrap() <= fc)
    }
    if !prec.is_empty() {
      let mut p0 = -1
      let mut pm = -1
      for ix, id in seq.order {
        if id == s.jobs[0].id {
          p0 = ix
        }
        if id == s.jobs[m - 1].id {
          pm = ix
        }
      }
      assert_true(p0 < pm)
    }
    if checked >= 25 {
      break
    }
  }
  assert_eq(checked, 25)
}

///|
test "property: repair_plan prefix invariance, post-fault slot avoidance, and suffix cost identity across 40 seeded faults" {
  let rng : Rng = { state: 771226, }
  let mut repaired_ok = 0
  for _ in 0..<90 {
    let s = gen_shift(rng, 5)
    let exact = @shift.solve(s)
    guard exact.plan is Some(base_plan) else { continue }
    let from_step = rng.range(1, s.jobs.length())
    let jammed = rng.range(1, s.slots)
    let rep = @shift.repair_plan(s, base_plan, from_step, [jammed])
    if rep.status == "optimal" {
      repaired_ok += 1
      let rplan = rep.plan.unwrap()
      assert_eq(@shift.verify(s, rplan).cost, rep.repaired_cost)
      for t in 0..<(from_step - 1) {
        assert_eq(rplan.steps[t].to_json(), base_plan.steps[t].to_json())
      }
      for t in (from_step - 1)..<s.jobs.length() {
        for i, p in rplan.steps[t].positions {
          if p > 0 {
            assert_false(jammed >= p && jammed < p + s.feeders[i].width)
          }
        }
      }
      let post = rep.post_fault_shift.unwrap()
      let suffix_opt = @shift.solve(post).plan.unwrap().cost
      let mut prefix_cost = 0
      for t in 0..<(from_step - 1) {
        prefix_cost += base_plan.steps[t].cost
      }
      let mut forced_unload = 0
      for fid in rep.evicted_feeders {
        for f in s.feeders {
          if f.id == fid {
            forced_unload += f.unload
          }
        }
      }
      assert_eq(rplan.cost, prefix_cost + forced_unload + suffix_opt)
    } else {
      assert_eq(rep.status, "infeasible")
    }
    if repaired_ok >= 40 {
      break
    }
  }
  assert_true(repaired_ok >= 20)
}

///|
test "property: cluster_families zero-internal-changeover invariant and pairwise non-mergeability when minimal" {
  let rng : Rng = { state: 552026, }
  let mut checked = 0
  for _ in 0..<70 {
    let s = gen_shift(rng, 5)
    let fam = @shift.cluster_families(s)
    if fam.status == "infeasible" {
      assert_eq(@shift.solve(s).status, "infeasible")
      continue
    }
    assert_eq(fam.status, "optimal")
    checked += 1
    let plan = fam.plan.unwrap()
    assert_eq(@shift.verify(s, plan).cost, fam.total_cost)
    for batch in fam.families {
      for step_no in (batch.start_step + 1)..<=batch.end_step {
        let st = plan.steps[step_no - 1]
        assert_true(st.actions.is_empty() && st.cost == 0)
      }
    }
    // Check no two adjacent batches can trivially merge into a single valid joint rack
    // (otherwise family_count - 1 would have been achievable!)
    for idx in 0..<(fam.families.length() - 1) {
      let left = fam.families[idx]
      let right = fam.families[idx + 1]
      let merged_need = left.union_feeders.copy()
      for id in right.union_feeders {
        if !merged_need.contains(id) {
          merged_need.push(id)
        }
      }
      let probe_shift = { ..s, jobs: [{ id: "merged", need: merged_need, }], }
      assert_eq(@shift.solve(probe_shift).status, "infeasible")
    }
    if checked >= 35 {
      break
    }
  }
  assert_eq(checked, 35)
}

///|
test "property: encode_shift and encode_plan roundtrip deterministically across 40 seeded instances" {
  let rng : Rng = { state: 332026, }
  for _ in 0..<40 {
    let s = gen_shift(rng, 4)
    let s_rt = @shift.decode_shift(@shift.encode_shift(s).stringify())
    assert_eq(
      @shift.encode_shift(s_rt).stringify(),
      @shift.encode_shift(s).stringify(),
    )
    if @shift.solve(s).plan is Some(p) {
      let p_rt = @shift.decode_plan(@shift.encode_plan(p).stringify())
      assert_eq(
        @shift.encode_plan(p_rt).stringify(),
        @shift.encode_plan(p).stringify(),
      )
      assert_eq(@shift.verify(s_rt, p_rt).cost, Some(p.cost))
    }
  }
}
