///|
/// Dual-bank / detachable feeder-cart partitioning report.
/// Left bank occupies slots `1..=left_slots`; right bank occupies `(left_slots + 1)..=slots`.
/// No mounted feeder in `plan` may straddle the physical boundary `left_slots | left_slots + 1`.
pub(all) struct BankSplitReport {
  status : String
  job : String
  left_slots : Int32
  right_slots : Int32
  unsplit_cost : Int32?
  split_cost : Int32?
  boundary_penalty : Int32?
  left_actions : Int32
  right_actions : Int32
  left_cost : Int32
  right_cost : Int32
  static_left_feeders : Array[String]
  static_right_feeders : Array[String]
  probes : Int32
  plan : Plan?
}

///|
pub extend BankSplitReport with ToJson::{to_json}

///|
/// Physical component reel parameters for one feeder.
pub(all) struct ReelSpec {
  feeder : String
  capacity : Int32
  initial_remaining : Int32
  splice_weight : Int32
}

///|
pub extend ReelSpec with ToJson::{to_json}

///|
pub extend ReelSpec with @json.FromJson::{from_json}

///|
/// Placements per single PCB for one feeder within a job.
pub(all) struct PartDemand {
  feeder : String
  per_board : Int32
}

///|
pub extend PartDemand with ToJson::{to_json}

///|
pub extend PartDemand with @json.FromJson::{from_json}

///|
/// Batch size (`boards`) and per-board feeder component counts for one job.
pub(all) struct JobDemand {
  job : String
  boards : Int32
  placements : Array[PartDemand]
}

///|
pub extend JobDemand with ToJson::{to_json}

///|
pub extend JobDemand with @json.FromJson::{from_json}

///|
/// Exact mid-shift reel exhaustion and splice event.
/// `step` and `trigger_board` are 1-based (`1..=jobs.length()` and `1..=job_demand.boards`).
pub(all) struct SpliceEvent {
  step : Int32
  job : String
  feeder : String
  slot : Int32
  trigger_board : Int32
  splices_in_job : Int32
  splice_cost : Int32
  remaining_after_job : Int32
}

///|
pub extend SpliceEvent with ToJson::{to_json}

///|
/// Cumulative component consumption and reel splice summary for one feeder across the shift.
pub(all) struct FeederReelSummary {
  feeder : String
  capacity : Int32
  initial_remaining : Int32
  consumed_parts : Int64
  splices : Int32
  splice_cost : Int32
  ending_remaining : Int32
}

///|
pub extend FeederReelSummary with ToJson::{to_json}

///|
/// Complete verified changeover + component reel splice report across a production shift.
pub(all) struct ReelPlanReport {
  changeover_cost : Int32
  total_splices : Int32
  total_splice_cost : Int32
  grand_total_cost : Int32
  total_boards : Int64
  total_placements : Int64
  events : Array[SpliceEvent]
  feeders : Array[FeederReelSummary]
}

///|
pub extend ReelPlanReport with ToJson::{to_json}

///|
/// Deterministic multi-stage solver & verifier benchmark workload summary.
pub(all) struct BenchmarkSummary {
  iterations : Int32
  total_verifications : Int32
  openpnp_optimal_cost : Int32
  dense_ktns_cost : Int32
  dag_16job_sequenced_cost : Int32
  repair_cost : Int32
  bank_split_cost : Int32
  total_splices : Int32
}

///|
pub extend BenchmarkSummary with ToJson::{to_json}

///|
fn non_straddling_starts(
  s : Shift,
  feeder_index : Int32,
  left_slots : Int32,
) -> Array[Int32] {
  let f = s.feeders[feeder_index]
  let out : Array[Int32] = []
  let max_start = s.slots - f.width + 1
  for p in 1..<=max_start {
    if fits(s, feeder_index, p) {
      let end_slot = p + f.width - 1
      let straddles = p <= left_slots && end_slot > left_slots
      if !straddles {
        out.push(p)
      }
    }
  }
  out
}

///|
/// Partition a single `Shift` rack into two physical feeder banks / detachable carts:
/// Cart A (`1..=left_slots`) and Cart B (`(left_slots + 1)..=slots`).
///
/// Guarantees that no mounted feeder in any planned step straddles the cart boundary,
/// while preserving `verify(s, plan)` compatibility with the original `Shift` `s`
/// (including step-1 unloading/relocating any unlocked initial feeder that straddled the gap).
pub fn plan_bank_split(
  s : Shift,
  left_slots : Int32,
  budget~ : Int32 = 500000,
) -> BankSplitReport raise InputError {
  validate(s)
  if budget < 1 || budget > 2000000 {
    raise Invalid("budget outside 1..2000000")
  }
  if left_slots < 1 || left_slots >= s.slots {
    raise Invalid(
      "left_slots must split the rack within 1..\{s.slots - 1} (slots=\{s.slots})",
    )
  }
  let right_slots = s.slots - left_slots
  let mut probes_used = 0

  // Baseline unsplit cost (best of exact solve or KTNS within 1/3 budget)
  let base_budget = if budget / 3 >= 1 { budget / 3 } else { 1 }
  let mut unsplit_cost : Int32? = None
  let base_exact = solve(s, budget=base_budget)
  probes_used += base_exact.probes + base_exact.edges
  if base_exact.plan is Some(bp) {
    unsplit_cost = Some(bp.cost)
  } else {
    let base_ktns = ktns(s, budget=base_budget)
    probes_used += base_ktns.probes
    if base_ktns.plan is Some(kp) {
      unsplit_cost = Some(kp.cost)
    }
  }

  // Check if any locked feeder initially straddles the split boundary
  let clean_initial = s.initial.copy()
  let mut forced_step1_unload_cost = 0
  let forced_unloads : Array[(Int32, Int32)] = []
  for i, f in s.feeders {
    let p = s.initial[i]
    if p > 0 {
      let end_slot = p + f.width - 1
      if p <= left_slots && end_slot > left_slots {
        if f.locked {
          return {
            status: "infeasible",
            job: s.jobs[0].id,
            left_slots,
            right_slots,
            unsplit_cost,
            split_cost: None,
            boundary_penalty: None,
            left_actions: 0,
            right_actions: 0,
            left_cost: 0,
            right_cost: 0,
            static_left_feeders: [],
            static_right_feeders: [],
            probes: probes_used,
            plan: None,
          }
        }
        clean_initial[i] = 0
        forced_step1_unload_cost += f.unload
        forced_unloads.push((i, p))
      }
    }
  }

  // Check whether any required feeder has zero valid non-straddling starts
  let split_feeders : Array[Feeder] = []
  for i, f in s.feeders {
    let valid = non_straddling_starts(s, i, left_slots)
    if valid.is_empty() {
      // If any job requires this feeder (or it is locked), the split is physically infeasible
      for j in s.jobs {
        if j.need.contains(f.id) || f.locked {
          return {
            status: "infeasible",
            job: j.id,
            left_slots,
            right_slots,
            unsplit_cost,
            split_cost: None,
            boundary_penalty: None,
            left_actions: 0,
            right_actions: 0,
            left_cost: 0,
            right_cost: 0,
            static_left_feeders: [],
            static_right_feeders: [],
            probes: probes_used,
            plan: None,
          }
        }
      }
      // Unused wide unlocked feeder: constrain to dummy valid start? No, Shift requires starts in 1..slots-width+1.
      // Since valid is empty only when width > left_slots && width > right_slots (or blocked),
      // keep original f.starts if never mounted & never needed, and ensure clean_initial[i] == 0.
      split_feeders.push(f)
    } else {
      split_feeders.push({ ..f, starts: valid, })
    }
  }

  let split_shift : Shift = {
    slots: s.slots,
    blocked: s.blocked,
    feeders: split_feeders,
    initial: clean_initial,
    jobs: s.jobs,
  }
  validate(split_shift)

  let rem_budget = if budget - probes_used >= 1 {
    budget - probes_used
  } else {
    1
  }
  let mut solved = solve(split_shift, budget=rem_budget)
  probes_used += solved.probes + solved.edges
  if solved.status == "limit" {
    let k_fallback = ktns(split_shift, budget=rem_budget)
    probes_used += k_fallback.probes
    solved = k_fallback
  }

  match solved.plan {
    None =>
      {
        status: solved.status,
        job: solved.job,
        left_slots,
        right_slots,
        unsplit_cost,
        split_cost: None,
        boundary_penalty: None,
        left_actions: 0,
        right_actions: 0,
        left_cost: 0,
        right_cost: 0,
        static_left_feeders: [],
        static_right_feeders: [],
        probes: probes_used,
        plan: None,
      }
    Some(raw_plan) => {
      // Reconstruct full step-1 actions from original `s.initial` if any straddling initial feeder was evicted
      let final_plan : Plan = if forced_unloads.is_empty() {
        raw_plan
      } else {
        let step0_pos = raw_plan.steps[0].positions
        let step0_rebuilt = change(s, s.jobs[0], s.initial, step0_pos)
        let new_steps = raw_plan.steps.copy()
        new_steps[0] = step0_rebuilt
        let mut recomputed_total = 0
        for st in new_steps {
          recomputed_total += st.cost
        }
        ignore(forced_step1_unload_cost)
        { steps: new_steps, cost: recomputed_total, }
      }

      let feeder_idx : Map[String, Int32] = Map([])
      for i, f in s.feeders {
        feeder_idx[f.id] = i
      }
      let mut left_actions = 0
      let mut right_actions = 0
      let mut left_cost = 0
      let mut right_cost = 0
      let touched = Array::make(s.feeders.length(), false)
      for st in final_plan.steps {
        for a in st.actions {
          let ix = feeder_idx[a.feeder]
          touched[ix] = true
          let w = if a.kind == "load" {
            s.feeders[ix].load
          } else {
            s.feeders[ix].unload
          }
          if a.slot <= left_slots {
            left_actions += 1
            left_cost += w
          } else {
            right_actions += 1
            right_cost += w
          }
        }
      }
      let static_left : Array[String] = []
      let static_right : Array[String] = []
      for i, f in s.feeders {
        let p0 = final_plan.steps[0].positions[i]
        if p0 > 0 && !touched[i] && s.initial[i] == p0 {
          if p0 <= left_slots {
            static_left.push(f.id)
          } else {
            static_right.push(f.id)
          }
        }
      }
      let penalty = match unsplit_cost {
        Some(uc) => Some(final_plan.cost - uc)
        None => None
      }
      {
        status: solved.status,
        job: "",
        left_slots,
        right_slots,
        unsplit_cost,
        split_cost: Some(final_plan.cost),
        boundary_penalty: penalty,
        left_actions,
        right_actions,
        left_cost,
        right_cost,
        static_left_feeders: static_left,
        static_right_feeders: static_right,
        probes: probes_used,
        plan: Some(final_plan),
      }
    }
  }
}

///|
fn checked_i64_to_i32(val : Int64, label : String) -> Int32 raise InputError {
  if val < -2147483648L || val > 2147483647L {
    raise Invalid("\{label} overflows Int32 (\{val})")
  }
  val.to_int()
}

///|
/// Simulate exact component tape consumption across a verified `Plan` and schedule
/// mid-shift reel splices using checked 64-bit arithmetic.
///
/// Rejects unverified plans, duplicate/unknown feeders or jobs, out-of-range capacities,
/// or positive part demands for feeders not declared in `job.need`.
pub fn plan_reel_splices(
  s : Shift,
  plan : Plan,
  reels : Array[ReelSpec],
  demands : Array[JobDemand],
) -> ReelPlanReport raise InputError {
  let check = verify(s, plan)
  if check.finding is Some(f) {
    raise Invalid("plan failed verification: \{f.code} (\{f.detail})")
  }
  let feeder_idx : Map[String, Int32] = Map([])
  for i, f in s.feeders {
    feeder_idx[f.id] = i
  }

  let cap_by_feeder = Array::make(s.feeders.length(), 10000)
  let init_rem_by_feeder = Array::make(s.feeders.length(), 10000)
  let weight_by_feeder = Array::make(s.feeders.length(), 5)
  let seen_reels : Array[String] = []
  for r in reels {
    guard feeder_idx.get(r.feeder) is Some(ix) else {
      raise Invalid("unknown feeder '\{r.feeder}' in reel specifications")
    }
    if seen_reels.contains(r.feeder) {
      raise Invalid("duplicate reel specification for feeder '\{r.feeder}'")
    }
    if r.capacity < 1 || r.capacity > 1000000 {
      raise Invalid("reel capacity for '\{r.feeder}' must be within 1..1000000")
    }
    if r.initial_remaining < 0 || r.initial_remaining > r.capacity {
      raise Invalid(
        "initial_remaining for '\{r.feeder}' must be within 0..\{r.capacity}",
      )
    }
    if r.splice_weight < 1 || r.splice_weight > 100000 {
      raise Invalid("splice_weight for '\{r.feeder}' must be within 1..100000")
    }
    seen_reels.push(r.feeder)
    cap_by_feeder[ix] = r.capacity
    init_rem_by_feeder[ix] = r.initial_remaining
    weight_by_feeder[ix] = r.splice_weight
  }

  if demands.length() != s.jobs.length() {
    raise Invalid(
      "demands length (\{demands.length()}) must match shift jobs length (\{s.jobs.length()})",
    )
  }

  let cur_rem : Array[Int64] = init_rem_by_feeder.map(v => v.to_int64())
  let consumed_total : Array[Int64] = Array::make(s.feeders.length(), 0L)
  let splices_total : Array[Int64] = Array::make(s.feeders.length(), 0L)
  let splice_cost_total : Array[Int64] = Array::make(s.feeders.length(), 0L)
  let events : Array[SpliceEvent] = []
  let mut total_boards : Int64 = 0L
  let mut total_placements : Int64 = 0L

  for step_idx, job in s.jobs {
    let jd = demands[step_idx]
    if jd.job != job.id {
      raise Invalid(
        "demand at step \{step_idx + 1} expected job '\{job.id}', got '\{jd.job}'",
      )
    }
    if jd.boards < 1 || jd.boards > 100000 {
      raise Invalid("boards for job '\{job.id}' must be within 1..100000")
    }
    if jd.placements.is_empty() {
      raise Invalid("placements for job '\{job.id}' must not be empty")
    }
    total_boards += jd.boards.to_int64()
    let seen_parts : Array[String] = []
    let boards64 = jd.boards.to_int64()

    for pd in jd.placements {
      guard feeder_idx.get(pd.feeder) is Some(ix) else {
        raise Invalid(
          "job '\{job.id}' demand references unknown feeder '\{pd.feeder}'",
        )
      }
      if seen_parts.contains(pd.feeder) {
        raise Invalid(
          "job '\{job.id}' has duplicate placement count for '\{pd.feeder}'",
        )
      }
      if !job.need.contains(pd.feeder) {
        raise Invalid(
          "job '\{job.id}' consumes feeder '\{pd.feeder}' not listed in job.need",
        )
      }
      if pd.per_board < 1 || pd.per_board > 10000 {
        raise Invalid(
          "per_board count for '\{pd.feeder}' in '\{job.id}' must be within 1..10000",
        )
      }
      seen_parts.push(pd.feeder)
      let per64 = pd.per_board.to_int64()
      let need64 = boards64 * per64
      total_placements += need64
      consumed_total[ix] += need64

      let rem_before = cur_rem[ix]
      if rem_before >= need64 {
        cur_rem[ix] = rem_before - need64
      } else {
        // First board (1-based) that cannot be completed without splicing a fresh reel:
        // `full_boards = rem_before / per64`, so board `full_boards + 1` triggers the splice.
        let trigger64 = rem_before / per64 + 1L
        let deficit = need64 - rem_before
        let cap64 = cap_by_feeder[ix].to_int64()
        let splices64 = (deficit + cap64 - 1L) / cap64
        let rem_after = rem_before + splices64 * cap64 - need64
        let cost64 = splices64 * weight_by_feeder[ix].to_int64()
        cur_rem[ix] = rem_after
        splices_total[ix] += splices64
        splice_cost_total[ix] += cost64
        events.push({
          step: step_idx + 1,
          job: job.id,
          feeder: pd.feeder,
          slot: plan.steps[step_idx].positions[ix],
          trigger_board: checked_i64_to_i32(trigger64, "trigger_board"),
          splices_in_job: checked_i64_to_i32(splices64, "splices_in_job"),
          splice_cost: checked_i64_to_i32(cost64, "splice_cost"),
          remaining_after_job: checked_i64_to_i32(
            rem_after, "remaining_after_job",
          ),
        })
      }
    }
  }

  let summaries : Array[FeederReelSummary] = []
  let mut all_splices64 : Int64 = 0L
  let mut all_splice_cost64 : Int64 = 0L
  for i, f in s.feeders {
    all_splices64 += splices_total[i]
    all_splice_cost64 += splice_cost_total[i]
    summaries.push({
      feeder: f.id,
      capacity: cap_by_feeder[i],
      initial_remaining: init_rem_by_feeder[i],
      consumed_parts: consumed_total[i],
      splices: checked_i64_to_i32(splices_total[i], "feeder splices"),
      splice_cost: checked_i64_to_i32(
        splice_cost_total[i],
        "feeder splice_cost",
      ),
      ending_remaining: checked_i64_to_i32(cur_rem[i], "ending_remaining"),
    })
  }

  let total_splices = checked_i64_to_i32(all_splices64, "total_splices")
  let total_splice_cost = checked_i64_to_i32(
    all_splice_cost64, "total_splice_cost",
  )
  let grand_total_cost = checked_i64_to_i32(
    plan.cost.to_int64() + all_splice_cost64,
    "grand_total_cost",
  )
  {
    changeover_cost: plan.cost,
    total_splices,
    total_splice_cost,
    grand_total_cost,
    total_boards,
    total_placements,
    events,
    feeders: summaries,
  }
}

///|
/// Execute a deterministic multi-stage benchmark workload across all core solvers and verifiers.
pub fn run_benchmark_suite(
  iterations~ : Int32 = 20,
) -> BenchmarkSummary raise InputError {
  if iterations < 1 || iterations > 500 {
    raise Invalid("benchmark iterations must be within 1..500")
  }
  // Stage 1: 12-slot mixed-width multi-board shift
  let mixed_shift : Shift = {
    slots: 12,
    blocked: [7],
    feeders: [
      {
        id: "R10K",
        width: 1,
        starts: [1, 2, 3],
        load: 3,
        unload: 2,
        locked: false,
      },
      {
        id: "C100N",
        width: 1,
        starts: [2, 3, 4],
        load: 3,
        unload: 2,
        locked: false,
      },
      {
        id: "MCU",
        width: 2,
        starts: [1, 5, 8, 10],
        load: 6,
        unload: 4,
        locked: false,
      },
      {
        id: "USBC",
        width: 3,
        starts: [4, 8],
        load: 9,
        unload: 6,
        locked: false,
      },
      {
        id: "BUCK",
        width: 2,
        starts: [3, 5, 8],
        load: 6,
        unload: 4,
        locked: false,
      },
      {
        id: "LDO",
        width: 1,
        starts: [5, 6, 11],
        load: 3,
        unload: 2,
        locked: false,
      },
      {
        id: "CAN",
        width: 2,
        starts: [8, 10],
        load: 6,
        unload: 4,
        locked: false,
      },
      {
        id: "FID_CAL",
        width: 1,
        starts: [12],
        load: 10,
        unload: 10,
        locked: true,
      },
    ],
    initial: [1, 2, 0, 0, 0, 0, 0, 12],
    jobs: [
      { id: "b1-top", need: ["R10K", "C100N", "MCU", "USBC"], },
      { id: "b1-bot", need: ["R10K", "C100N", "LDO"], },
      { id: "b2-top", need: ["R10K", "BUCK", "CAN", "MCU"], },
      { id: "b2-bot", need: ["C100N", "LDO", "CAN"], },
    ],
  }

  // Stage 2: 10-slot dense permutation rack for KTNS
  let dense_feeders : Array[Feeder] = Array::makei(10, i => {
    id: "D\{i}",
    width: 1,
    starts: [],
    load: 4,
    unload: 2,
    locked: false,
  })
  let dense_shift : Shift = {
    slots: 10,
    blocked: [],
    feeders: dense_feeders,
    initial: Array::make(10, 0),
    jobs: [
      {
        id: "dense-a",
        need: ["D0", "D1", "D2", "D3", "D4", "D5", "D6", "D7", "D8", "D9"],
      },
      { id: "dense-b", need: ["D1", "D3", "D5", "D7", "D9"], },
      { id: "dense-c", need: ["D0", "D2", "D4", "D6", "D8", "D9"], },
    ],
  }

  // Stage 3: 16-job alternating wide-feeder precedence DAG (>12 jobs!)
  let dag_jobs : Array[Job] = []
  let dag_prec : Array[Precedence] = []
  for b in 0..<8 {
    let top_id = "P\{b}-Top"
    let bot_id = "P\{b}-Bot"
    let heavy = if b % 2 == 0 { "USBC" } else { "CAN" }
    dag_jobs.push({ id: top_id, need: ["R10K", "MCU", heavy], })
    dag_jobs.push({ id: bot_id, need: ["C100N", "LDO"], })
    dag_prec.push({ before: top_id, after: bot_id, })
  }
  let dag_shift : Shift = { ..mixed_shift, jobs: dag_jobs, }

  let reels : Array[ReelSpec] = [
    { feeder: "R10K", capacity: 500, initial_remaining: 200, splice_weight: 4, },
    {
      feeder: "C100N",
      capacity: 500,
      initial_remaining: 300,
      splice_weight: 4,
    },
    { feeder: "USBC", capacity: 100, initial_remaining: 40, splice_weight: 8, },
  ]
  let demands : Array[JobDemand] = [
    {
      job: "b1-top",
      boards: 60,
      placements: [
        { feeder: "R10K", per_board: 5, },
        { feeder: "USBC", per_board: 1, },
      ],
    },
    {
      job: "b1-bot",
      boards: 60,
      placements: [{ feeder: "R10K", per_board: 4, }],
    },
    {
      job: "b2-top",
      boards: 50,
      placements: [{ feeder: "R10K", per_board: 3, }],
    },
    {
      job: "b2-bot",
      boards: 50,
      placements: [{ feeder: "C100N", per_board: 8, }],
    },
  ]

  let mut verifications = 0
  let mut last_opt = 0
  let mut last_ktns = 0
  let mut last_seq16 = 0
  let mut last_repair = 0
  let mut last_split = 0
  let mut last_splices = 0

  for _iter in 0..<iterations {
    let s_out = solve(mixed_shift)
    let s_plan = match s_out.plan {
      Some(p) => p
      None => raise Invalid("benchmark solve unexpectedly failed")
    }
    if verify(mixed_shift, s_plan).finding is Some(_) {
      raise Invalid("benchmark solve verification failed")
    }
    verifications += 1
    last_opt = s_plan.cost

    let k_out = ktns(dense_shift)
    let k_plan = match k_out.plan {
      Some(p) => p
      None => raise Invalid("benchmark ktns unexpectedly failed")
    }
    if verify(dense_shift, k_plan).finding is Some(_) {
      raise Invalid("benchmark ktns verification failed")
    }
    verifications += 1
    last_ktns = k_plan.cost

    let seq_out = sequence_shift(dag_shift, precedences=dag_prec, budget=200000)
    let seq_plan = match seq_out.plan {
      Some(p) => p
      None => raise Invalid("benchmark sequence_shift unexpectedly failed")
    }
    let reord = reorder_shift(dag_shift, seq_out.order)
    if verify(reord, seq_plan).finding is Some(_) {
      raise Invalid("benchmark sequence_shift verification failed")
    }
    verifications += 1
    last_seq16 = seq_plan.cost

    let rep_out = repair_plan(mixed_shift, s_plan, 2, [3])
    let rep_plan = match rep_out.plan {
      Some(p) => p
      None => raise Invalid("benchmark repair_plan unexpectedly failed")
    }
    if verify(mixed_shift, rep_plan).finding is Some(_) {
      raise Invalid("benchmark repair_plan verification failed")
    }
    verifications += 1
    last_repair = rep_plan.cost

    let split_out = plan_bank_split(mixed_shift, 6)
    let split_plan = match split_out.plan {
      Some(p) => p
      None => raise Invalid("benchmark plan_bank_split unexpectedly failed")
    }
    if verify(mixed_shift, split_plan).finding is Some(_) {
      raise Invalid("benchmark plan_bank_split verification failed")
    }
    verifications += 1
    last_split = split_plan.cost

    let reel_out = plan_reel_splices(mixed_shift, s_plan, reels, demands)
    last_splices = reel_out.total_splices
  }

  {
    iterations,
    total_verifications: verifications,
    openpnp_optimal_cost: last_opt,
    dense_ktns_cost: last_ktns,
    dag_16job_sequenced_cost: last_seq16,
    repair_cost: last_repair,
    bank_split_cost: last_split,
    total_splices: last_splices,
  }
}
