///|
/// Result of precedence-constrained batch job sequencing.
pub(all) struct SequenceOutcome {
  status : String
  order : Array[String]
  fixed_cost : Int32?
  best_cost : Int32?
  saved_cost : Int32?
  evaluated_orders : Int32
  probes : Int32
  plan : Plan?
}

///|
pub extend SequenceOutcome with ToJson::{to_json}

///|
/// Validate precedence constraints against `s.jobs` and return adjacency bitmasks/lists.
/// Rejects unknown job IDs, self-dependencies, duplicate edges, and dependency cycles.
pub fn validate_precedences(
  s : Shift,
  precedences : Array[Precedence],
) -> Array[Array[Int32]] raise InputError {
  validate(s)
  let m = s.jobs.length()
  let job_idx : Map[String, Int32] = Map([])
  for i, j in s.jobs {
    job_idx[j.id] = i
  }
  let prereqs : Array[Array[Int32]] = Array::makei(m, _ => [])
  let succs : Array[Array[Int32]] = Array::makei(m, _ => [])
  let indeg : Array[Int32] = Array::make(m, 0)

  for edge in precedences {
    guard job_idx.get(edge.before) is Some(u) else {
      raise Invalid("unknown precedence job '\{edge.before}'")
    }
    guard job_idx.get(edge.after) is Some(v) else {
      raise Invalid("unknown precedence job '\{edge.after}'")
    }
    if u == v {
      raise Invalid("self-precedence on job '\{edge.before}'")
    }
    if prereqs[v].contains(u) {
      raise Invalid("duplicate precedence '\{edge.before} -> \{edge.after}'")
    }
    prereqs[v].push(u)
    succs[u].push(v)
    indeg[v] += 1
  }

  let queue : Array[Int32] = []
  for i in 0..<m {
    if indeg[i] == 0 {
      queue.push(i)
    }
  }
  let mut head = 0
  let mut visited = 0
  while head < queue.length() {
    let u = queue[head]
    head += 1
    visited += 1
    for v in succs[u] {
      indeg[v] -= 1
      if indeg[v] == 0 {
        queue.push(v)
      }
    }
  }
  if visited != m {
    raise Invalid("cyclic job precedence constraints")
  }
  prereqs
}

///|
/// Return a copy of `s` with `jobs` permuted into `order`.
pub fn reorder_shift(
  s : Shift,
  order : Array[String],
) -> Shift raise InputError {
  validate(s)
  if order.length() != s.jobs.length() {
    raise Invalid("order length must match shift jobs length")
  }
  let by_id : Map[String, Job] = Map([])
  for j in s.jobs {
    by_id[j.id] = j
  }
  let seen : Array[String] = []
  let reordered : Array[Job] = []
  for id in order {
    if seen.contains(id) {
      raise Invalid("duplicate job '\{id}' in sequence order")
    }
    guard by_id.get(id) is Some(j) else {
      raise Invalid("unknown job '\{id}' in sequence order")
    }
    seen.push(id)
    reordered.push(j)
  }
  { ..s, jobs: reordered, }
}

///|
priv struct SeqLayerEntry {
  pos : Array[Int32]
  mut cost : Int32
}

///|
/// Optimize the execution order of up to 12 jobs subject to `precedences`,
/// minimizing total feeder changeover weight via Branch-and-Bound over exact rack DP layers.
pub fn optimize_sequence(
  s : Shift,
  precedences~ : Array[Precedence] = [],
  budget~ : Int32 = 500000,
) -> SequenceOutcome raise InputError {
  let prereqs = validate_precedences(s, precedences)
  if budget < 1 || budget > 2000000 {
    raise Invalid("budget outside 1..2000000")
  }
  let m = s.jobs.length()
  if m > 12 {
    raise Invalid("exact sequence optimization supports 1..12 jobs (got \{m})")
  }
  let feeder_idx : Map[String, Int32] = Map([])
  for i, f in s.feeders {
    feeder_idx[f.id] = i
  }
  let job_need_mask : Array[Int32] = Array::make(m, 0)
  let prereq_mask : Array[Int32] = Array::make(m, 0)
  for t, j in s.jobs {
    let mut mask = 0
    for id in j.need {
      mask = mask | (1 << feeder_idx[id])
    }
    job_need_mask[t] = mask
    let mut pmask = 0
    for u in prereqs[t] {
      pmask = pmask | (1 << u)
    }
    prereq_mask[t] = pmask
  }

  let mut work_used = 0
  let catalogs : Array[Array[Array[Int32]]] = []
  for j in s.jobs {
    let c = patterns(s, j, budget - work_used)
    work_used += c.probes
    if c.limited {
      return {
        status: "limit",
        order: [],
        fixed_cost: None,
        best_cost: None,
        saved_cost: None,
        evaluated_orders: 0,
        probes: work_used,
        plan: None,
      }
    }
    if c.rows.is_empty() {
      return {
        status: "infeasible",
        order: [],
        fixed_cost: None,
        best_cost: None,
        saved_cost: None,
        evaluated_orders: 0,
        probes: work_used,
        plan: None,
      }
    }
    catalogs.push(c.rows)
  }

  // Evaluate fixed input order first (if it satisfies precedences) as initial incumbent
  let mut fixed_respects_prec = true
  let mut seen_fixed = 0
  for t in 0..<m {
    if (prereq_mask[t] & seen_fixed) != prereq_mask[t] {
      fixed_respects_prec = false
      break
    }
    seen_fixed = seen_fixed | (1 << t)
  }
  let mut fixed_cost_opt : Int32? = None
  let mut best_cost_val : Int32 = 2147483647
  let mut best_order_idx : Array[Int32] = []
  if fixed_respects_prec {
    let baseline = solve(s, budget~)
    if baseline.plan is Some(p) {
      fixed_cost_opt = Some(p.cost)
      best_cost_val = p.cost
      best_order_idx = Array::makei(m, i => i)
    }
  }

  let full_mask = (1 << m) - 1
  let chosen : Array[Int32] = Array::make(m, 0)
  let mut evaluated_orders = 0
  let mut hit_limit = false

  // Admissible lower bound for extending a state `entry` across remaining jobs `rem_mask`:
  // Every feeder required by any remaining job that is currently off-rack (`pos[i] == 0`)
  // must be loaded at least once (`+ f.load`).
  fn state_lower_bound(entry : SeqLayerEntry, rem_need_mask : Int32) -> Int32 {
    let mut lb = entry.cost
    for i, f in s.feeders {
      if ((rem_need_mask >> i) & 1) == 1 && entry.pos[i] == 0 {
        lb += f.load
      }
    }
    lb
  }

  fn search(
    depth : Int32,
    done_mask : Int32,
    layer : Array[SeqLayerEntry],
  ) -> Unit {
    if hit_limit {
      return
    }
    if depth == m {
      evaluated_orders += 1
      let mut low = layer[0].cost
      for k in 1..<layer.length() {
        if layer[k].cost < low {
          low = layer[k].cost
        }
      }
      if low < best_cost_val || best_order_idx.is_empty() {
        best_cost_val = low
        best_order_idx = chosen.copy()
      }
      return
    }

    let mut rem_need_mask = 0
    let candidates : Array[(Int32, Int32)] = []
    for j in 0..<m {
      if ((done_mask >> j) & 1) == 0 {
        rem_need_mask = rem_need_mask | job_need_mask[j]
        if (prereq_mask[j] & done_mask) == prereq_mask[j] {
          // Score candidate job by overlap between its requirements and current cheapest rack
          let overlap = job_need_mask[j]
          let mut missing_penalty = 0
          let ref_pos = layer[0].pos
          for i, f in s.feeders {
            if ((overlap >> i) & 1) == 1 && ref_pos[i] == 0 {
              missing_penalty += f.load
            }
          }
          candidates.push((j, missing_penalty))
        }
      }
    }

    let mut layer_lb = 2147483647
    for entry in layer {
      let lb = state_lower_bound(entry, rem_need_mask)
      if lb < layer_lb {
        layer_lb = lb
      }
    }
    if !best_order_idx.is_empty() && layer_lb >= best_cost_val {
      return
    }

    candidates.sort_by((a, b) => a.1.compare(b.1))

    for pair in candidates {
      let j = pair.0
      let next_layer : Array[SeqLayerEntry] = []
      let index : Map[String, Int32] = Map([])
      let next_done = done_mask | (1 << j)
      let mut next_rem_need = 0
      if next_done != full_mask {
        for u in 0..<m {
          if ((next_done >> u) & 1) == 0 {
            next_rem_need = next_rem_need | job_need_mask[u]
          }
        }
      }

      for prev in layer {
        if state_lower_bound(prev, rem_need_mask) >= best_cost_val &&
          !best_order_idx.is_empty() {
          continue
        }
        for row in catalogs[j] {
          if work_used >= budget {
            hit_limit = true
            return
          }
          work_used += 1
          let pos = retain(s, prev.pos, row)
          let total = prev.cost + price(s, prev.pos, pos)
          let cand_entry : SeqLayerEntry = { pos, cost: total, }
          if !best_order_idx.is_empty() &&
            state_lower_bound(cand_entry, next_rem_need) >= best_cost_val {
            continue
          }
          let key = Json(pos).stringify()
          match index.get(key) {
            None => {
              index[key] = next_layer.length()
              next_layer.push(cand_entry)
            }
            Some(ix) =>
              if total < next_layer[ix].cost {
                next_layer[ix].cost = total
              }
          }
        }
      }
      if !next_layer.is_empty() {
        chosen[depth] = j
        search(depth + 1, next_done, next_layer)
        if hit_limit {
          return
        }
      }
    }
  }

  let root_layer : Array[SeqLayerEntry] = [{ pos: s.initial, cost: 0, }]
  search(0, 0, root_layer)

  if best_order_idx.is_empty() {
    return {
      status: "limit",
      order: [],
      fixed_cost: fixed_cost_opt,
      best_cost: None,
      saved_cost: None,
      evaluated_orders,
      probes: work_used,
      plan: None,
    }
  }

  let order_ids = best_order_idx.map(ix => s.jobs[ix].id)
  let reordered = reorder_shift(s, order_ids)
  let solved = solve(reordered, budget=2000000)
  match solved.plan {
    Some(plan) => {
      let saved = match fixed_cost_opt {
        Some(fc) => Some(fc - plan.cost)
        None => None
      }
      {
        status: if hit_limit {
          "feasible"
        } else {
          "optimal"
        },
        order: order_ids,
        fixed_cost: fixed_cost_opt,
        best_cost: Some(plan.cost),
        saved_cost: saved,
        evaluated_orders,
        probes: work_used,
        plan: Some(plan),
      }
    }
    None =>
      {
        status: "limit",
        order: order_ids,
        fixed_cost: fixed_cost_opt,
        best_cost: None,
        saved_cost: None,
        evaluated_orders,
        probes: work_used,
        plan: None,
      }
  }
}

///|
/// Weighted Keep-Tool-Needed-Soonest (KTNS) lookahead heuristic for dense and multi-slot racks.
/// Prioritizes retaining feeders needed in near-future jobs and placing newly loaded feeders into
/// slots least contested by upcoming wide/constrained feeders, evicting furthest-future idle feeders first.
pub fn ktns(s : Shift, budget~ : Int32 = 500000) -> Outcome raise InputError {
  validate(s)
  if budget < 1 || budget > 2000000 {
    raise Invalid("budget outside 1..2000000")
  }
  let n_feeders = s.feeders.length()
  let n_jobs = s.jobs.length()
  let inf_step = n_jobs + 100

  // Precompute next_use[t][i]: earliest job index >= t that requires feeder i
  let next_use : Array[Array[Int32]] = Array::makei(n_jobs + 1, _ => {
    Array::make(n_feeders, inf_step)
  })
  for t = n_jobs - 1; t >= 0; t = t - 1 {
    for i in 0..<n_feeders {
      next_use[t][i] = if s.jobs[t].need.contains(s.feeders[i].id) {
        t
      } else {
        next_use[t + 1][i]
      }
    }
  }

  // Precompute valid starts per feeder and per-slot future contention score
  let valid_starts : Array[Array[Int32]] = s.feeders.mapi((i, _f) => {
    let a : Array[Int32] = []
    for p in 1..<=s.slots {
      if fits(s, i, p) {
        a.push(p)
      }
    }
    a
  })

  let mut previous = s.initial.copy()
  let steps : Array[Step] = []
  let mut total_probes = 0
  let mut total_cost = 0

  for t, job in s.jobs {
    // Compute future slot demand score for jobs (t+1)..<n_jobs in Int64 to prevent Int32 overflow
    let slot_pressure : Array[Int64] = Array::make(s.slots + 1, 0L)
    for u in (t + 1)..<n_jobs {
      let horizon_weight = (n_jobs - u).to_int64()
      for i, f in s.feeders {
        if s.jobs[u].need.contains(f.id) && !valid_starts[i].is_empty() {
          // Tighter domain feeders exert higher pressure on their allowed slots
          let scarcity = (64 / valid_starts[i].length() + 1).to_int64()
          for p in valid_starts[i] {
            for k in p..<(p + f.width) {
              slot_pressure[k] += horizon_weight * scarcity
            }
          }
        }
      }
    }

    // Attempt direct KTNS placement keeping mounted required feeders in place
    let pos = Array::make(n_feeders, 0)
    let owner = Array::make(s.slots + 1, -1)
    for b in s.blocked {
      owner[b] = -2
    }
    let to_place : Array[Int32] = []
    for i, f in s.feeders {
      if f.locked || (job.need.contains(f.id) && previous[i] > 0) {
        pos[i] = previous[i]
        for k in pos[i]..<(pos[i] + f.width) {
          owner[k] = i
        }
      } else if job.need.contains(f.id) {
        to_place.push(i)
      }
    }
    // Mount idle feeders tentatively so we know exact eviction penalties
    for i, p in previous {
      if p > 0 && pos[i] == 0 {
        let mut free = true
        for k in p..<(p + s.feeders[i].width) {
          if owner[k] != -1 {
            free = false
            break
          }
        }
        if free {
          pos[i] = p
          for k in p..<(p + s.feeders[i].width) {
            owner[k] = i
          }
        }
      }
    }

    // Place unmounted required feeders in MRV (most constrained first) order
    to_place.sort_by((a, b) => {
      valid_starts[a].length().compare(valid_starts[b].length())
    })
    let mut direct_ok = true
    for i in to_place {
      let f = s.feeders[i]
      let mut best_slot = -1
      let mut best_score : Int64 = 9223372036854775807L
      for p in valid_starts[i] {
        if total_probes >= budget {
          return {
            status: "limit",
            job: job.id,
            probes: total_probes,
            edges: steps.length(),
            states: steps.length() + 1,
            plan: None,
          }
        }
        total_probes += 1
        let evicted : Array[Int32] = []
        let mut blocked_by_mandatory = false
        let mut pressure_sum : Int64 = 0L
        for k in p..<(p + f.width) {
          pressure_sum += slot_pressure[k]
          let occ = owner[k]
          if occ == -2 {
            blocked_by_mandatory = true
            break
          }
          if occ >= 0 {
            if s.feeders[occ].locked || job.need.contains(s.feeders[occ].id) {
              blocked_by_mandatory = true
              break
            }
            if !evicted.contains(occ) {
              evicted.push(occ)
            }
          }
        }
        if blocked_by_mandatory {
          continue
        }
        // KTNS eviction score in Int64: vacant slots have 0 eviction cost; otherwise penalize
        // evicting feeders needed soon (`next_use[t + 1][ev]` small) and heavy `(unload + load)` feeders.
        let mut evict_score : Int64 = 0L
        for ev in evicted {
          let dist = next_use[t + 1][ev] - t
          let weight = (s.feeders[ev].unload +
          (if next_use[t + 1][ev] < n_jobs { s.feeders[ev].load } else { 0 })).to_int64()
          let urgency = (if dist >= n_jobs {
            1
          } else {
            (n_jobs - dist + 1) * 100
          }).to_int64()
          evict_score += weight * urgency + 50L
        }
        let candidate_score = evict_score * 1000L + pressure_sum
        if candidate_score < best_score {
          best_score = candidate_score
          best_slot = p
        }
      }
      if best_slot < 0 {
        direct_ok = false
        break
      }
      // Evict any idle feeders overlapping [best_slot, best_slot + f.width)
      for k in best_slot..<(best_slot + f.width) {
        let occ = owner[k]
        if occ >= 0 {
          let old_p = pos[occ]
          for x in old_p..<(old_p + s.feeders[occ].width) {
            owner[x] = -1
          }
          pos[occ] = 0
        }
      }
      pos[i] = best_slot
      for k in best_slot..<(best_slot + f.width) {
        owner[k] = i
      }
    }

    let chosen_pos = if direct_ok {
      pos
    } else {
      // Fallback to bounded backtracking search when already-mounted required feeders must shift
      let fallback = patterns(
        s,
        job,
        budget - total_probes,
        first_only=true,
        prefer=Some(previous),
      )
      total_probes += fallback.probes
      if fallback.limited {
        return {
          status: "limit",
          job: job.id,
          probes: total_probes,
          edges: steps.length(),
          states: steps.length() + 1,
          plan: None,
        }
      }
      if fallback.rows.is_empty() {
        return {
          status: "infeasible",
          job: job.id,
          probes: total_probes,
          edges: steps.length(),
          states: steps.length() + 1,
          plan: None,
        }
      }
      // Retain idle feeders in KTNS priority order (soonest needed first!)
      let mandatory = fallback.rows[0]
      let next_rack = mandatory.copy()
      let occ_slots = Array::make(s.slots + 1, false)
      for b in s.blocked {
        occ_slots[b] = true
      }
      for i, p in mandatory {
        if p > 0 {
          for k in p..<(p + s.feeders[i].width) {
            occ_slots[k] = true
          }
        }
      }
      let idle_mounted : Array[Int32] = []
      for i, p in previous {
        if p > 0 && next_rack[i] == 0 {
          idle_mounted.push(i)
        }
      }
      idle_mounted.sort_by((a, b) => {
        let cmp = next_use[t + 1][a].compare(next_use[t + 1][b])
        if cmp != 0 {
          cmp
        } else {
          (s.feeders[b].unload + s.feeders[b].load).compare(
            s.feeders[a].unload + s.feeders[a].load,
          )
        }
      })
      for i in idle_mounted {
        let p = previous[i]
        let mut free = true
        for k in p..<(p + s.feeders[i].width) {
          if occ_slots[k] {
            free = false
            break
          }
        }
        if free {
          next_rack[i] = p
          for k in p..<(p + s.feeders[i].width) {
            occ_slots[k] = true
          }
        }
      }
      next_rack
    }

    let step = change(s, job, previous, chosen_pos)
    steps.push(step)
    total_cost += step.cost
    previous = chosen_pos
  }

  {
    status: "feasible",
    job: "",
    probes: total_probes,
    edges: steps.length(),
    states: steps.length() + 1,
    plan: Some({ steps, cost: total_cost, }),
  }
}

///|
fn evaluate_order_cost(
  s : Shift,
  order_idx : Array[Int32],
  step_budget : Int32,
) -> (Int32?, Plan?, Int32, String) raise InputError {
  let order_ids = order_idx.map(ix => s.jobs[ix].id)
  let cand = reorder_shift(s, order_ids)
  let k_res = ktns(cand, budget=step_budget)
  match k_res.plan {
    Some(kp) => (Some(kp.cost), Some(kp), k_res.probes, "feasible")
    None => (None, None, k_res.probes, k_res.status)
  }
}

///|
fn respects_prereqs_order(
  order_idx : Array[Int32],
  prereqs : Array[Array[Int32]],
) -> Bool {
  let pos_of : Array[Int32] = Array::make(order_idx.length(), -1)
  for pos, j in order_idx {
    pos_of[j] = pos
  }
  for j in 0..<order_idx.length() {
    for u in prereqs[j] {
      if pos_of[u] >= pos_of[j] {
        return false
      }
    }
  }
  true
}

///|
/// Full-domain (`1..64` jobs) precedence-constrained batch sequencer.
///
/// Uses exact Branch-and-Bound (`optimize_sequence`) when `jobs.length() <= 12`
/// and falls back seamlessly to topological weighted-overlap construction plus
/// precedence-safe adjacent-swap and relocation local search for `13..64` jobs
/// or dense racks whose per-job catalog exceeds exact enumeration limits.
pub fn sequence_shift(
  s : Shift,
  precedences~ : Array[Precedence] = [],
  budget~ : Int32 = 500000,
) -> SequenceOutcome raise InputError {
  let prereqs = validate_precedences(s, precedences)
  if budget < 1 || budget > 2000000 {
    raise Invalid("budget outside 1..2000000")
  }
  let m = s.jobs.length()
  if m <= 12 {
    let exact = optimize_sequence(s, precedences~, budget~)
    if exact.status == "optimal" ||
      exact.status == "feasible" ||
      exact.status == "infeasible" {
      return exact
    }
  }

  let feeder_idx : Map[String, Int32] = Map([])
  for i, f in s.feeders {
    feeder_idx[f.id] = i
  }
  let job_need_mask : Array[Int32] = Array::make(m, 0)
  for t, j in s.jobs {
    let mut mask = 0
    for id in j.need {
      mask = mask | (1 << feeder_idx[id])
    }
    job_need_mask[t] = mask
  }

  let mut probes_used = 0
  let mut evaluated_orders = 0
  let per_eval_budget = if budget / 8 > 2000 { budget / 8 } else { budget }

  // Verify every individual job is physically mountable before searching permutations
  for j in s.jobs {
    if probes_used >= budget {
      return {
        status: "limit",
        order: [],
        fixed_cost: None,
        best_cost: None,
        saved_cost: None,
        evaluated_orders,
        probes: probes_used,
        plan: None,
      }
    }
    let c = patterns(s, j, budget - probes_used, first_only=true)
    probes_used += c.probes
    if c.limited {
      return {
        status: "limit",
        order: [],
        fixed_cost: None,
        best_cost: None,
        saved_cost: None,
        evaluated_orders,
        probes: probes_used,
        plan: None,
      }
    }
    if c.rows.is_empty() {
      return {
        status: "infeasible",
        order: [],
        fixed_cost: None,
        best_cost: None,
        saved_cost: None,
        evaluated_orders,
        probes: probes_used,
        plan: None,
      }
    }
  }

  let identity_order = Array::makei(m, i => i)
  let mut fixed_cost_opt : Int32? = None
  let mut best_order = identity_order.copy()
  let mut best_cost : Int32 = 2147483647
  let mut best_plan : Plan? = None

  if respects_prereqs_order(identity_order, prereqs) && probes_used < budget {
    let (fc, fp, pr, _) = evaluate_order_cost(
      s,
      identity_order,
      budget - probes_used,
    )
    probes_used += pr
    if fc is Some(c) {
      evaluated_orders += 1
      fixed_cost_opt = Some(c)
      best_cost = c
      best_plan = fp
    }
  }

  // Build topological weighted-overlap greedy order
  let indeg : Array[Int32] = Array::makei(m, j => prereqs[j].length())
  let done : Array[Bool] = Array::make(m, false)
  let greedy_order : Array[Int32] = []
  let mut active_mask = 0
  for i, p in s.initial {
    if p > 0 {
      active_mask = active_mask | (1 << i)
    }
  }
  for _step in 0..<m {
    let mut pick = -1
    let mut best_gain : Int64 = -9223372036854775807L
    for j in 0..<m {
      if !done[j] && indeg[j] == 0 {
        let need_m = job_need_mask[j]
        let mut gain : Int64 = 0L
        for i, f in s.feeders {
          let bit = 1 << i
          let w = (f.load + f.unload).to_int64()
          if (need_m & bit) != 0 {
            if (active_mask & bit) != 0 {
              gain += w * 100L
            } else {
              gain -= f.load.to_int64() * 30L
            }
          }
        }
        if gain > best_gain {
          best_gain = gain
          pick = j
        }
      }
    }
    done[pick] = true
    greedy_order.push(pick)
    active_mask = job_need_mask[pick]
    for v in 0..<m {
      if !done[v] && prereqs[v].contains(pick) {
        indeg[v] -= 1
      }
    }
  }

  if probes_used < budget {
    let rem = if budget - probes_used < per_eval_budget {
      budget - probes_used
    } else {
      per_eval_budget
    }
    let (gc, gp, pr, _) = evaluate_order_cost(s, greedy_order, rem)
    probes_used += pr
    if gc is Some(c) {
      evaluated_orders += 1
      if c < best_cost || best_plan is None {
        best_cost = c
        best_order = greedy_order.copy()
        best_plan = gp
      }
    }
  }

  // Precedence-safe adjacent-swap and single-job relocation local search
  let mut improved = true
  let mut passes = 0
  while improved && passes < 4 && probes_used < budget && best_plan is Some(_) {
    improved = false
    passes += 1
    // Pass A: precedence-safe adjacent swaps
    for idx in 0..<(m - 1) {
      if probes_used >= budget {
        break
      }
      let a = best_order[idx]
      let b = best_order[idx + 1]
      if prereqs[b].contains(a) {
        continue
      }
      let trial = best_order.copy()
      trial[idx] = b
      trial[idx + 1] = a
      let rem = if budget - probes_used < per_eval_budget {
        budget - probes_used
      } else {
        per_eval_budget
      }
      let (tc, tp, pr, _) = evaluate_order_cost(s, trial, rem)
      probes_used += pr
      if tc is Some(c) {
        evaluated_orders += 1
        if c < best_cost {
          best_cost = c
          best_order = trial
          best_plan = tp
          improved = true
        }
      }
    }
    // Pass B: group jobs sharing heavy feeders via precedence-safe single-job insertion
    for src in 1..<m {
      if probes_used >= budget {
        break
      }
      let job_u = best_order[src]
      // Earliest index allowed by prerequisites of job_u
      let mut min_dst = 0
      for pos in 0..<src {
        if prereqs[job_u].contains(best_order[pos]) {
          min_dst = pos + 1
        }
      }
      if min_dst >= src {
        continue
      }
      // Pick target position immediately after most similar earlier job in min_dst..<src
      let mut target_dst = -1
      let mut best_sim : Int64 = 0L
      for pos in min_dst..<src {
        let shared = job_need_mask[job_u] & job_need_mask[best_order[pos]]
        if shared != 0 {
          let mut sim : Int64 = 0L
          for i, f in s.feeders {
            if ((shared >> i) & 1) == 1 {
              sim += (f.load + f.unload).to_int64()
            }
          }
          if sim > best_sim && pos + 1 < src {
            best_sim = sim
            target_dst = pos + 1
          }
        }
      }
      if target_dst >= min_dst && target_dst < src {
        let trial : Array[Int32] = []
        for pos in 0..<m {
          if pos == target_dst {
            trial.push(job_u)
          }
          if pos != src {
            trial.push(best_order[pos])
          }
        }
        if respects_prereqs_order(trial, prereqs) {
          let rem = if budget - probes_used < per_eval_budget {
            budget - probes_used
          } else {
            per_eval_budget
          }
          let (tc, tp, pr, _) = evaluate_order_cost(s, trial, rem)
          probes_used += pr
          if tc is Some(c) {
            evaluated_orders += 1
            if c < best_cost {
              best_cost = c
              best_order = trial
              best_plan = tp
              improved = true
            }
          }
        }
      }
    }
  }

  match best_plan {
    None =>
      {
        status: "limit",
        order: [],
        fixed_cost: fixed_cost_opt,
        best_cost: None,
        saved_cost: None,
        evaluated_orders,
        probes: probes_used,
        plan: None,
      }
    Some(kp) => {
      let order_ids = best_order.map(ix => s.jobs[ix].id)
      let reordered = reorder_shift(s, order_ids)
      // Upgrade rack plan with exact DP if budget permits and exact DP improves on KTNS
      let mut final_plan = kp
      let mut final_cost = kp.cost
      if probes_used < budget {
        let exact_try = solve(reordered, budget=budget - probes_used)
        probes_used += exact_try.probes + exact_try.edges
        if exact_try.plan is Some(ep) && ep.cost <= final_cost {
          final_plan = ep
          final_cost = ep.cost
        }
      }
      // Also upgrade fixed_cost with exact DP when initial order respected precedences
      if respects_prereqs_order(identity_order, prereqs) && probes_used < budget {
        let fixed_exact = solve(s, budget=budget - probes_used)
        probes_used += fixed_exact.probes + fixed_exact.edges
        if fixed_exact.plan is Some(fep) {
          match fixed_cost_opt {
            Some(fc) => if fep.cost < fc { fixed_cost_opt = Some(fep.cost) }
            None => fixed_cost_opt = Some(fep.cost)
          }
        }
      }
      let saved = match fixed_cost_opt {
        Some(fc) => Some(fc - final_cost)
        None => None
      }
      {
        status: "feasible",
        order: order_ids,
        fixed_cost: fixed_cost_opt,
        best_cost: Some(final_cost),
        saved_cost: saved,
        evaluated_orders,
        probes: probes_used,
        plan: Some(final_plan),
      }
    }
  }
}
