///|
/// Result of mid-shift jammed-slot fault recovery starting at 1-based `from_step`.
pub(all) struct RepairOutcome {
  status : String
  from_step : Int32
  evicted_feeders : Array[String]
  original_cost : Int32
  repaired_cost : Int32?
  delta_cost : Int32?
  disrupted_slots : Int32
  probes : Int32
  post_fault_shift : Shift?
  plan : Plan?
}

///|
pub extend RepairOutcome with ToJson::{to_json}

///|
/// One contiguous zero-internal-changeover product family batch.
pub(all) struct FamilyBatch {
  family_id : Int32
  start_step : Int32
  end_step : Int32
  jobs : Array[String]
  union_feeders : Array[String]
  positions : Array[Int32]
  setup_cost : Int32
}

///|
pub extend FamilyBatch with ToJson::{to_json}

///|
/// Result of clustering contiguous jobs into zero-internal-changeover setup families.
pub(all) struct FamilyOutcome {
  status : String
  job : String
  family_count : Int32
  total_cost : Int32?
  probes : Int32
  families : Array[FamilyBatch]
  plan : Plan?
}

///|
pub extend FamilyOutcome with ToJson::{to_json}

///|
/// Per-feeder physical mount/unmount churn across a verified plan.
pub(all) struct FeederChurn {
  feeder : String
  loads : Int32
  unloads : Int32
  jobs_required : Int32
  steps_mounted : Int32
  cost : Int32
}

///|
pub extend FeederChurn with ToJson::{to_json}

///|
/// Per-step rack occupancy and changeover breakdown.
pub(all) struct StepAudit {
  step : Int32
  job : String
  loads : Int32
  unloads : Int32
  cost : Int32
  active_slots : Int32
  idle_slots : Int32
  free_slots : Int32
}

///|
pub extend StepAudit with ToJson::{to_json}

///|
/// Complete deterministic shop-floor audit of a verified `Plan`.
pub(all) struct PlanAudit {
  total_cost : Int32
  no_retain_cost : Int32
  retention_savings : Int32
  total_loads : Int32
  total_unloads : Int32
  zero_change_steps : Int32
  peak_occupied_slots : Int32
  available_slots : Int32
  steps : Array[StepAudit]
  feeder_churn : Array[FeederChurn]
}

///|
pub extend PlanAudit with ToJson::{to_json}

///|
/// Side-by-side comparison between a baseline plan and a candidate plan on the same `Shift`.
pub(all) struct PlanComparison {
  baseline_cost : Int32
  candidate_cost : Int32
  saved_cost : Int32
  baseline_actions : Int32
  candidate_actions : Int32
  saved_actions : Int32
  baseline_zero_change_steps : Int32
  candidate_zero_change_steps : Int32
}

///|
pub extend PlanComparison with ToJson::{to_json}

///|
priv struct RepairNode {
  pos : Array[Int32]
  mut total : Int32
  mut disruption : Int32
  mut parent : Int32
}

///|
fn count_step_disruption(a : Array[Int32], b : Array[Int32]) -> Int32 {
  let mut diff = 0
  for i in 0..<a.length() {
    if a[i] != b[i] {
      diff += 1
    }
  }
  diff
}

///|
/// Repair a verified `plan` when `newly_blocked` rack slots jam immediately before
/// 1-based `from_step` (`1..=s.jobs.length()`).
///
/// Prefix steps `1..<from_step` are preserved verbatim. Suffix steps `from_step..=m`
/// avoid all original + newly blocked slots, minimizing physical changeover weight
/// first and slot deviations from `plan` second.
pub fn repair_plan(
  s : Shift,
  plan : Plan,
  from_step : Int32,
  newly_blocked : Array[Int32],
  budget~ : Int32 = 500000,
) -> RepairOutcome raise InputError {
  validate(s)
  if budget < 1 || budget > 2000000 {
    raise Invalid("budget outside 1..2000000")
  }
  let m = s.jobs.length()
  if from_step < 1 || from_step > m {
    raise Invalid("from_step must be within 1..\{m}")
  }
  let baseline_check = verify(s, plan)
  if baseline_check.finding is Some(f) {
    raise Invalid("baseline plan failed verification: \{f.code} (\{f.detail})")
  }
  let seen_new : Array[Int32] = []
  let combined_blocked = s.blocked.copy()
  for b in newly_blocked {
    if b < 1 || b > s.slots || seen_new.contains(b) {
      raise Invalid("invalid or repeated newly blocked slot \{b}")
    }
    seen_new.push(b)
    if !combined_blocked.contains(b) {
      combined_blocked.push(b)
    }
  }
  combined_blocked.sort_by((a, b) => a.compare(b))

  let pre_pos = if from_step == 1 {
    s.initial.copy()
  } else {
    plan.steps[from_step - 2].positions.copy()
  }

  let evicted_feeders : Array[String] = []
  let locked_conflict : Array[String] = []
  let clean_pre_pos = pre_pos.copy()
  let mut forced_unload_cost = 0

  for i, f in s.feeders {
    let p = pre_pos[i]
    if p > 0 {
      let mut hits_new_block = false
      for k in p..<(p + f.width) {
        if combined_blocked.contains(k) {
          hits_new_block = true
          break
        }
      }
      if hits_new_block {
        evicted_feeders.push(f.id)
        if f.locked {
          locked_conflict.push(f.id)
        } else {
          clean_pre_pos[i] = 0
          forced_unload_cost += f.unload
        }
      }
    }
  }

  if !locked_conflict.is_empty() {
    return {
      status: "infeasible",
      from_step,
      evicted_feeders,
      original_cost: plan.cost,
      repaired_cost: None,
      delta_cost: None,
      disrupted_slots: 0,
      probes: 0,
      post_fault_shift: None,
      plan: None,
    }
  }

  let suffix_jobs : Array[Job] = []
  for t in (from_step - 1)..<m {
    suffix_jobs.push(s.jobs[t])
  }
  let post_shift : Shift = {
    slots: s.slots,
    blocked: combined_blocked,
    feeders: s.feeders,
    initial: clean_pre_pos,
    jobs: suffix_jobs,
  }
  validate(post_shift)

  // Lexicographic exact DP over post_shift: minimize (total_cost, disruption_vs_plan)
  let root : RepairNode = {
    pos: post_shift.initial,
    total: 0,
    disruption: 0,
    parent: -1,
  }
  let layers = [[root]]
  let mut probes = 0
  let mut edges = 0
  let mut states = 1

  for rel_t, j in post_shift.jobs {
    let orig_pos = plan.steps[from_step - 1 + rel_t].positions
    let c = patterns(
      post_shift,
      j,
      budget - probes - edges,
      prefer=Some(orig_pos),
    )
    probes += c.probes
    if c.limited {
      return {
        status: "limit",
        from_step,
        evicted_feeders,
        original_cost: plan.cost,
        repaired_cost: None,
        delta_cost: None,
        disrupted_slots: 0,
        probes: probes + edges,
        post_fault_shift: Some(post_shift),
        plan: None,
      }
    }
    if c.rows.is_empty() {
      return {
        status: "infeasible",
        from_step,
        evicted_feeders,
        original_cost: plan.cost,
        repaired_cost: None,
        delta_cost: None,
        disrupted_slots: 0,
        probes: probes + edges,
        post_fault_shift: Some(post_shift),
        plan: None,
      }
    }
    let layer : Array[RepairNode] = []
    let index : Map[String, Int32] = Map([])
    for k, prev in layers[rel_t] {
      for row in c.rows {
        if probes + edges >= budget {
          return {
            status: "limit",
            from_step,
            evicted_feeders,
            original_cost: plan.cost,
            repaired_cost: None,
            delta_cost: None,
            disrupted_slots: 0,
            probes: probes + edges,
            post_fault_shift: Some(post_shift),
            plan: None,
          }
        }
        edges += 1
        let pos = retain(post_shift, prev.pos, row)
        let total = prev.total + price(post_shift, prev.pos, pos)
        let dis = prev.disruption + count_step_disruption(pos, orig_pos)
        let key = Json(pos).stringify()
        match index.get(key) {
          None => {
            if states >= 50000 {
              return {
                status: "limit",
                from_step,
                evicted_feeders,
                original_cost: plan.cost,
                repaired_cost: None,
                delta_cost: None,
                disrupted_slots: 0,
                probes: probes + edges,
                post_fault_shift: Some(post_shift),
                plan: None,
              }
            }
            index[key] = layer.length()
            layer.push({ pos, total, disruption: dis, parent: k, })
            states += 1
          }
          Some(ix) =>
            if total < layer[ix].total ||
              (total == layer[ix].total && dis < layer[ix].disruption) {
              layer[ix].total = total
              layer[ix].disruption = dis
              layer[ix].parent = k
            }
        }
      }
    }
    layers.push(layer)
  }

  let suffix_len = post_shift.jobs.length()
  let last = layers[suffix_len]
  let mut best_ix = 0
  for i, n in last {
    if n.total < last[best_ix].total ||
      (
        n.total == last[best_ix].total &&
        n.disruption < last[best_ix].disruption
      ) {
      best_ix = i
    }
  }
  let disrupted_slots = last[best_ix].disruption
  let suffix_positions : Array[Array[Int32]] = []
  let mut cursor = best_ix
  for rel_t = suffix_len; rel_t > 0; rel_t = rel_t - 1 {
    let n = layers[rel_t][cursor]
    cursor = n.parent
    suffix_positions.push(n.pos)
  }
  suffix_positions.rev_in_place()

  let repaired_steps : Array[Step] = []
  let mut total_repaired_cost = 0
  for t in 0..<(from_step - 1) {
    let st = plan.steps[t]
    repaired_steps.push(st)
    total_repaired_cost += st.cost
  }
  let mut cur_rack = pre_pos
  for rel_t, target_pos in suffix_positions {
    let job = s.jobs[from_step - 1 + rel_t]
    let st = change(s, job, cur_rack, target_pos)
    repaired_steps.push(st)
    total_repaired_cost += st.cost
    cur_rack = target_pos
  }
  ignore(forced_unload_cost)

  let repaired_plan : Plan = {
    steps: repaired_steps,
    cost: total_repaired_cost,
  }
  {
    status: "optimal",
    from_step,
    evicted_feeders,
    original_cost: plan.cost,
    repaired_cost: Some(total_repaired_cost),
    delta_cost: Some(total_repaired_cost - plan.cost),
    disrupted_slots,
    probes: probes + edges,
    post_fault_shift: Some(post_shift),
    plan: Some(repaired_plan),
  }
}

///|
priv struct FamNode {
  pos : Array[Int32]
  mut families : Int32
  mut cost : Int32
  mut prev_end : Int32
  mut prev_ix : Int32
}

///|
/// Partition contiguous jobs into the minimum number of zero-internal-changeover
/// product families (breaking ties by minimum total physical changeover weight),
/// and synthesize a replayable `Plan` where only family-leading steps change feeders.
pub fn cluster_families(
  s : Shift,
  budget~ : Int32 = 500000,
) -> FamilyOutcome raise InputError {
  validate(s)
  if budget < 1 || budget > 2000000 {
    raise Invalid("budget outside 1..2000000")
  }
  let m = s.jobs.length()
  let mut probes = 0
  let mut edges = 0

  // Verify every individual job is feasible first so infeasibility pinpoints the exact job
  for j in s.jobs {
    let single = patterns(s, j, budget - probes, first_only=true)
    probes += single.probes
    if single.limited {
      return {
        status: "limit",
        job: j.id,
        family_count: 0,
        total_cost: None,
        probes,
        families: [],
        plan: None,
      }
    }
    if single.rows.is_empty() {
      return {
        status: "infeasible",
        job: j.id,
        family_count: 0,
        total_cost: None,
        probes,
        families: [],
        plan: None,
      }
    }
  }

  // dp[k] holds Pareto-best (min families, then min cost) states after completing jobs 0..<k
  let dp : Array[Array[FamNode]] = Array::makei(m + 1, _ => [])
  let dp_index : Array[Map[String, Int32]] = Array::makei(m + 1, _ => Map([]))
  dp[0].push({
    pos: s.initial,
    families: 0,
    cost: 0,
    prev_end: -1,
    prev_ix: -1,
  })

  let mut total_states = 1

  for l in 0..<m {
    if dp[l].is_empty() {
      continue
    }
    // Prune dp[l] to states matching the minimum family count reaching l
    let mut min_fam_l = dp[l][0].families
    for node in dp[l] {
      if node.families < min_fam_l {
        min_fam_l = node.families
      }
    }

    let union_need : Array[String] = []
    for r in l..<m {
      for id in s.jobs[r].need {
        if !union_need.contains(id) {
          union_need.push(id)
        }
      }
      let union_job : Job = { id: s.jobs[l].id, need: union_need.copy(), }
      let cat = patterns(s, union_job, budget - probes - edges)
      probes += cat.probes
      if cat.limited {
        return {
          status: "limit",
          job: s.jobs[r].id,
          family_count: 0,
          total_cost: None,
          probes: probes + edges,
          families: [],
          plan: None,
        }
      }
      if cat.rows.is_empty() {
        // Monotonicity: no super-interval [l..=r'] with r' > r can fit on the rack
        break
      }

      let next_k = r + 1
      for prev_ix, prev in dp[l] {
        if prev.families > min_fam_l {
          continue
        }
        for row in cat.rows {
          if probes + edges >= budget {
            return {
              status: "limit",
              job: s.jobs[r].id,
              family_count: 0,
              total_cost: None,
              probes: probes + edges,
              families: [],
              plan: None,
            }
          }
          edges += 1
          let pos = retain(s, prev.pos, row)
          let cand_fam = prev.families + 1
          let cand_cost = prev.cost + price(s, prev.pos, pos)
          let key = Json(pos).stringify()
          match dp_index[next_k].get(key) {
            None => {
              if total_states >= 50000 {
                return {
                  status: "limit",
                  job: s.jobs[r].id,
                  family_count: 0,
                  total_cost: None,
                  probes: probes + edges,
                  families: [],
                  plan: None,
                }
              }
              dp_index[next_k][key] = dp[next_k].length()
              dp[next_k].push({
                pos,
                families: cand_fam,
                cost: cand_cost,
                prev_end: l,
                prev_ix,
              })
              total_states += 1
            }
            Some(ix) => {
              let cur = dp[next_k][ix]
              if cand_fam < cur.families ||
                (cand_fam == cur.families && cand_cost < cur.cost) {
                cur.families = cand_fam
                cur.cost = cand_cost
                cur.prev_end = l
                cur.prev_ix = prev_ix
              }
            }
          }
        }
      }
    }
  }

  let final_layer = dp[m]
  if final_layer.is_empty() {
    return {
      status: "limit",
      job: s.jobs[m - 1].id,
      family_count: 0,
      total_cost: None,
      probes: probes + edges,
      families: [],
      plan: None,
    }
  }

  let mut best_ix = 0
  for i, node in final_layer {
    let best = final_layer[best_ix]
    if node.families < best.families ||
      (node.families == best.families && node.cost < best.cost) {
      best_ix = i
    }
  }

  // Backtrack family intervals
  let raw_intervals : Array[(Int32, Int32, Array[Int32])] = []
  let mut cur_end = m
  let mut cur_ix = best_ix
  while cur_end > 0 {
    let node = dp[cur_end][cur_ix]
    let start_l = node.prev_end
    raw_intervals.push((start_l, cur_end - 1, node.pos))
    cur_end = start_l
    cur_ix = node.prev_ix
  }
  raw_intervals.rev_in_place()

  let families : Array[FamilyBatch] = []
  let steps : Array[Step] = []
  let mut prev_rack = s.initial
  let mut total_cost = 0

  for fam_idx, item in raw_intervals {
    let (l, r, fam_pos) = item
    let job_ids : Array[String] = []
    let union_feeders : Array[String] = []
    for f in s.feeders {
      let mut needed = false
      for t in l..<=r {
        if s.jobs[t].need.contains(f.id) {
          needed = true
          break
        }
      }
      if needed {
        union_feeders.push(f.id)
      }
    }
    let mut setup_cost = 0
    for t in l..<=r {
      job_ids.push(s.jobs[t].id)
      let st = if t == l {
        let first_step = change(s, s.jobs[t], prev_rack, fam_pos)
        setup_cost = first_step.cost
        first_step
      } else {
        change(s, s.jobs[t], fam_pos, fam_pos)
      }
      total_cost += st.cost
      steps.push(st)
    }
    prev_rack = fam_pos
    families.push({
      family_id: fam_idx + 1,
      start_step: l + 1,
      end_step: r + 1,
      jobs: job_ids,
      union_feeders,
      positions: fam_pos,
      setup_cost,
    })
  }

  {
    status: "optimal",
    job: "",
    family_count: families.length(),
    total_cost: Some(total_cost),
    probes: probes + edges,
    families,
    plan: Some({ steps, cost: total_cost, }),
  }
}

///|
/// Compute a deterministic shop-floor audit of a verified `Plan`, including
/// idle-retention savings vs a no-retention policy, slot conservation, and per-feeder churn.
pub fn audit_plan(s : Shift, plan : Plan) -> PlanAudit raise InputError {
  let check = verify(s, plan)
  if check.finding is Some(f) {
    raise Invalid("plan failed verification: \{f.code} (\{f.detail})")
  }
  let n_feeders = s.feeders.length()
  let available_slots = s.slots - s.blocked.length()
  let feeder_idx : Map[String, Int32] = Map([])
  for i, f in s.feeders {
    feeder_idx[f.id] = i
  }

  let f_loads = Array::make(n_feeders, 0)
  let f_unloads = Array::make(n_feeders, 0)
  let f_req = Array::make(n_feeders, 0)
  let f_mounted = Array::make(n_feeders, 0)
  let f_cost = Array::make(n_feeders, 0)

  let mut total_loads = 0
  let mut total_unloads = 0
  let mut zero_change_steps = 0
  let mut peak_occupied_slots = 0
  let step_audits : Array[StepAudit] = []

  let mut prev_no_retain = s.initial.copy()
  let mut no_retain_cost = 0

  for t, step in plan.steps {
    let job = s.jobs[t]
    let mut loads = 0
    let mut unloads = 0
    for a in step.actions {
      let ix = feeder_idx[a.feeder]
      if a.kind == "load" {
        loads += 1
        total_loads += 1
        f_loads[ix] += 1
        f_cost[ix] += s.feeders[ix].load
      } else {
        unloads += 1
        total_unloads += 1
        f_unloads[ix] += 1
        f_cost[ix] += s.feeders[ix].unload
      }
    }
    if step.actions.is_empty() {
      zero_change_steps += 1
    }

    let mut active_slots = 0
    let mut idle_slots = 0
    let cur_no_retain = Array::make(n_feeders, 0)
    for i, f in s.feeders {
      let req = job.need.contains(f.id)
      if req {
        f_req[i] += 1
      }
      if step.positions[i] > 0 {
        f_mounted[i] += 1
        if req {
          active_slots += f.width
        } else {
          idle_slots += f.width
        }
      }
      if f.locked || req {
        cur_no_retain[i] = step.positions[i]
      }
    }
    no_retain_cost += price(s, prev_no_retain, cur_no_retain)
    prev_no_retain = cur_no_retain

    let occupied = active_slots + idle_slots
    if occupied > peak_occupied_slots {
      peak_occupied_slots = occupied
    }
    let free_slots = available_slots - occupied
    step_audits.push({
      step: t + 1,
      job: job.id,
      loads,
      unloads,
      cost: step.cost,
      active_slots,
      idle_slots,
      free_slots,
    })
  }

  let churn : Array[FeederChurn] = []
  for i, f in s.feeders {
    churn.push({
      feeder: f.id,
      loads: f_loads[i],
      unloads: f_unloads[i],
      jobs_required: f_req[i],
      steps_mounted: f_mounted[i],
      cost: f_cost[i],
    })
  }

  {
    total_cost: plan.cost,
    no_retain_cost,
    retention_savings: no_retain_cost - plan.cost,
    total_loads,
    total_unloads,
    zero_change_steps,
    peak_occupied_slots,
    available_slots,
    steps: step_audits,
    feeder_churn: churn,
  }
}

///|
/// Compare a `baseline` plan (e.g. `greedy` or fixed-order) against a `candidate` plan.
pub fn compare_plans(
  s : Shift,
  baseline : Plan,
  candidate : Plan,
) -> PlanComparison raise InputError {
  let base_audit = audit_plan(s, baseline)
  let cand_audit = audit_plan(s, candidate)
  let base_actions = base_audit.total_loads + base_audit.total_unloads
  let cand_actions = cand_audit.total_loads + cand_audit.total_unloads
  {
    baseline_cost: base_audit.total_cost,
    candidate_cost: cand_audit.total_cost,
    saved_cost: base_audit.total_cost - cand_audit.total_cost,
    baseline_actions: base_actions,
    candidate_actions: cand_actions,
    saved_actions: base_actions - cand_actions,
    baseline_zero_change_steps: base_audit.zero_change_steps,
    candidate_zero_change_steps: cand_audit.zero_change_steps,
  }
}

///|
fn pad_right(s : String, width : Int32) -> String {
  let sb = StringBuilder()
  let mut count = 0
  for c in s {
    if count < width {
      sb.write_char(c)
      count += 1
    }
  }
  while count < width {
    sb.write_char(' ')
    count += 1
  }
  sb.to_string()
}

///|
fn short_cell_label(id : String, active : Bool) -> String {
  let chars : Array[Char] = []
  for c in id {
    chars.push(c)
  }
  let sb = StringBuilder()
  sb.write_char(if active { '[' } else { '(' })
  let limit = if chars.length() < 3 { chars.length() } else { 3 }
  for k in 0..<limit {
    sb.write_char(chars[k])
  }
  while sb.to_string().length() < 4 {
    sb.write_char('_')
  }
  sb.write_char(if active { ']' } else { ')' })
  sb.to_string()
}

///|
/// Render a deterministic ASCII slot-by-step rack occupancy diagram for a verified `Plan`.
/// `[xxx]` denotes an active required feeder, `(xxx)` a retained idle feeder,
/// `#####` a blocked slot, and `  .  ` an empty slot.
pub fn render_rack_ascii(s : Shift, plan : Plan) -> String raise InputError {
  let check = verify(s, plan)
  if check.finding is Some(f) {
    raise Invalid("plan failed verification: \{f.code} (\{f.detail})")
  }
  let out = StringBuilder()
  out.write_string(
    "Rack Map (slots=\{s.slots}, jobs=\{s.jobs.length()}, total_cost=\{plan.cost})\n",
  )
  out.write_string(pad_right("Step / Job", 18))
  for slot in 1..<=s.slots {
    let hdr = if slot < 10 { " S0\{slot} " } else { " S\{slot} " }
    out.write_string(" " + hdr)
  }
  out.write_string("  Cost\n")

  fn write_row(
    label : String,
    positions : Array[Int32],
    need : Array[String],
    cost_str : String,
  ) -> Unit {
    let cells = Array::make(s.slots + 1, "  .  ")
    for b in s.blocked {
      cells[b] = "#####"
    }
    for i, p in positions {
      if p > 0 {
        let f = s.feeders[i]
        let active = need.contains(f.id)
        let tag = short_cell_label(f.id, active)
        for k in p..<(p + f.width) {
          cells[k] = tag
        }
      }
    }
    out.write_string(pad_right(label, 18))
    for slot in 1..<=s.slots {
      out.write_string(" " + cells[slot])
    }
    out.write_string("  " + cost_str + "\n")
  }

  write_row("0. initial", s.initial, [], "-")
  for t, step in plan.steps {
    let lbl = "\{t + 1}. \{step.job}"
    write_row(lbl, step.positions, s.jobs[t].need, step.cost.to_string())
  }
  out.to_string()
}
