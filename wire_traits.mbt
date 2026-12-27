///|
/// Keep the wire contract explicit across the pre-1.0 and 1.0 compilers.
fn json_fields(
  value : Json,
  path : @json.JsonPath,
) -> Map[String, Json] raise @json.JsonDecodeError {
  guard value is Object(fields) else {
    raise @json.JsonDecodeError((path, "expected object"))
  }
  fields
}

///|
fn[T : @json.FromJson] required_field(
  fields : Map[String, Json],
  key : String,
  path : @json.JsonPath,
) -> T raise @json.JsonDecodeError {
  let context = path.add_key(key)
  guard fields.get(key) is Some(value) else {
    raise @json.JsonDecodeError((context, "missing field"))
  }
  @json.from_json(value, path=context)
}

///|
pub impl @json.FromJson for Feeder with fn from_json(value, path) {
  let fields = json_fields(value, path)
  {
    id: required_field(fields, "id", path),
    width: required_field(fields, "width", path),
    starts: required_field(fields, "starts", path),
    load: required_field(fields, "load", path),
    unload: required_field(fields, "unload", path),
    locked: required_field(fields, "locked", path),
  }
}

///|
pub impl @json.FromJson for Job with fn from_json(value, path) {
  let fields = json_fields(value, path)
  {
    id: required_field(fields, "id", path),
    need: required_field(fields, "need", path),
  }
}

///|
pub impl @json.FromJson for Shift with fn from_json(value, path) {
  let fields = json_fields(value, path)
  {
    slots: required_field(fields, "slots", path),
    blocked: required_field(fields, "blocked", path),
    feeders: required_field(fields, "feeders", path),
    initial: required_field(fields, "initial", path),
    jobs: required_field(fields, "jobs", path),
  }
}

///|
pub impl @json.FromJson for Action with fn from_json(value, path) {
  let fields = json_fields(value, path)
  {
    kind: required_field(fields, "kind", path),
    feeder: required_field(fields, "feeder", path),
    slot: required_field(fields, "slot", path),
  }
}

///|
pub impl @json.FromJson for Step with fn from_json(value, path) {
  let fields = json_fields(value, path)
  {
    job: required_field(fields, "job", path),
    positions: required_field(fields, "positions", path),
    actions: required_field(fields, "actions", path),
    cost: required_field(fields, "cost", path),
  }
}

///|
pub impl @json.FromJson for Plan with fn from_json(value, path) {
  let fields = json_fields(value, path)
  {
    steps: required_field(fields, "steps", path),
    cost: required_field(fields, "cost", path),
  }
}

///|
pub impl ToJson for Feeder with fn to_json(self) {
  {
    "id": Json(self.id),
    "width": Json(self.width),
    "starts": Json(self.starts),
    "load": Json(self.load),
    "unload": Json(self.unload),
    "locked": Json(self.locked),
  }
}

///|
pub impl ToJson for Job with fn to_json(self) {
  { "id": Json(self.id), "need": Json(self.need) }
}

///|
pub impl ToJson for Shift with fn to_json(self) {
  {
    "slots": Json(self.slots),
    "blocked": Json(self.blocked),
    "feeders": Json(self.feeders),
    "initial": Json(self.initial),
    "jobs": Json(self.jobs),
  }
}

///|
pub impl ToJson for Action with fn to_json(self) {
  {
    "kind": Json(self.kind),
    "feeder": Json(self.feeder),
    "slot": Json(self.slot),
  }
}

///|
pub impl ToJson for Step with fn to_json(self) {
  {
    "job": Json(self.job),
    "positions": Json(self.positions),
    "actions": Json(self.actions),
    "cost": Json(self.cost),
  }
}

///|
pub impl ToJson for Plan with fn to_json(self) {
  { "steps": Json(self.steps), "cost": Json(self.cost) }
}

///|
pub impl ToJson for Diagnosis with fn to_json(self) {
  {
    "status": Json(self.status),
    "job": Json(self.job),
    "conflict": Json(self.conflict),
    "minimal": Json(self.minimal),
    "probes": Json(self.probes),
  }
}

///|
pub impl ToJson for Finding with fn to_json(self) {
  {
    "code": Json(self.code),
    "step": Json(self.step),
    "action": Json(self.action),
    "detail": Json(self.detail),
  }
}

///|
pub impl ToJson for Verification with fn to_json(self) {
  match (self.cost, self.finding) {
    (Some(cost), None) => { "cost": Json(cost) }
    (None, Some(finding)) => { "finding": Json(finding) }
    (Some(cost), Some(finding)) =>
      { "cost": Json(cost), "finding": Json(finding) }
    (None, None) => Json::empty_object()
  }
}

///|
pub impl ToJson for Outcome with fn to_json(self) {
  let document : Json = {
    "status": Json(self.status),
    "job": Json(self.job),
    "probes": Json(self.probes),
    "edges": Json(self.edges),
    "states": Json(self.states),
  }
  if document is Object(fields) && self.plan is Some(plan) {
    fields["plan"] = Json(plan)
  }
  document
}

///|
pub impl @debug.Debug for InputError with fn to_repr(self) {
  match self {
    Invalid(message) => @debug.Repr(("Invalid", message))
  }
}

///|
fn[T : @json.FromJson] optional_field(
  fields : Map[String, Json],
  key : String,
  fallback : T,
  path : @json.JsonPath,
) -> T raise @json.JsonDecodeError {
  match fields.get(key) {
    Some(value) => @json.from_json(value, path=path.add_key(key))
    None => fallback
  }
}

///|
pub impl @json.FromJson for Precedence with fn from_json(value, path) {
  let fields = json_fields(value, path)
  {
    before: required_field(fields, "before", path),
    after: required_field(fields, "after", path),
  }
}

///|
pub impl ToJson for Precedence with fn to_json(self) {
  { "before": Json(self.before), "after": Json(self.after) }
}

///|
pub impl @json.FromJson for BoardExtract with fn from_json(value, path) {
  let fields = json_fields(value, path)
  {
    board: required_field(fields, "board", path),
    side: required_field(fields, "side", path),
    total_rows: required_field(fields, "total_rows", path),
    placed_rows: required_field(fields, "placed_rows", path),
    skipped_rows: required_field(fields, "skipped_rows", path),
    unique_parts: required_field(fields, "unique_parts", path),
  }
}

///|
pub impl ToJson for BoardExtract with fn to_json(self) {
  {
    "board": Json(self.board),
    "side": Json(self.side),
    "total_rows": Json(self.total_rows),
    "placed_rows": Json(self.placed_rows),
    "skipped_rows": Json(self.skipped_rows),
    "unique_parts": Json(self.unique_parts),
  }
}

///|
pub impl @json.FromJson for CatalogItem with fn from_json(value, path) {
  let fields = json_fields(value, path)
  {
    part_id: required_field(fields, "part_id", path),
    feeder_id: optional_field(fields, "feeder_id", "", path),
    tape_mm: optional_field(fields, "tape_mm", 8, path),
    width: optional_field(fields, "width", 0, path),
    starts: optional_field(fields, "starts", [], path),
    load: optional_field(fields, "load", 0, path),
    unload: optional_field(fields, "unload", 0, path),
    locked: optional_field(fields, "locked", false, path),
    initial_slot: optional_field(fields, "initial_slot", 0, path),
  }
}

///|
pub impl ToJson for CatalogItem with fn to_json(self) {
  {
    "part_id": Json(self.part_id),
    "feeder_id": Json(self.feeder_id),
    "tape_mm": Json(self.tape_mm),
    "width": Json(self.width),
    "starts": Json(self.starts),
    "load": Json(self.load),
    "unload": Json(self.unload),
    "locked": Json(self.locked),
    "initial_slot": Json(self.initial_slot),
  }
}

///|
pub impl ToJson for BomShiftBundle with fn to_json(self) {
  let mappings : Array[Json] = self.part_to_feeder.map(pair => {
    ({ "part_id": Json(pair.0), "feeder_id": Json(pair.1) } : Json)
  })
  {
    "shift": Json(self.shift),
    "boards": Json(self.boards),
    "part_to_feeder": Json(mappings),
    "precedences": Json(self.precedences),
  }
}

///|
pub impl ToJson for SequenceOutcome with fn to_json(self) {
  let document : Json = {
    "status": Json(self.status),
    "order": Json(self.order),
    "evaluated_orders": Json(self.evaluated_orders),
    "probes": Json(self.probes),
  }
  if document is Object(fields) {
    if self.fixed_cost is Some(fc) {
      fields["fixed_cost"] = Json(fc)
    }
    if self.best_cost is Some(bc) {
      fields["best_cost"] = Json(bc)
    }
    if self.saved_cost is Some(sc) {
      fields["saved_cost"] = Json(sc)
    }
    if self.plan is Some(plan) {
      fields["plan"] = Json(plan)
    }
  }
  document
}

///|
pub impl ToJson for RepairOutcome with fn to_json(self) {
  let document : Json = {
    "status": Json(self.status),
    "from_step": Json(self.from_step),
    "evicted_feeders": Json(self.evicted_feeders),
    "original_cost": Json(self.original_cost),
    "disrupted_slots": Json(self.disrupted_slots),
    "probes": Json(self.probes),
  }
  if document is Object(fields) {
    if self.repaired_cost is Some(rc) {
      fields["repaired_cost"] = Json(rc)
    }
    if self.delta_cost is Some(dc) {
      fields["delta_cost"] = Json(dc)
    }
    if self.post_fault_shift is Some(ps) {
      fields["post_fault_shift"] = Json(ps)
    }
    if self.plan is Some(plan) {
      fields["plan"] = Json(plan)
    }
  }
  document
}

///|
pub impl ToJson for FamilyBatch with fn to_json(self) {
  {
    "family_id": Json(self.family_id),
    "start_step": Json(self.start_step),
    "end_step": Json(self.end_step),
    "jobs": Json(self.jobs),
    "union_feeders": Json(self.union_feeders),
    "positions": Json(self.positions),
    "setup_cost": Json(self.setup_cost),
  }
}

///|
pub impl ToJson for FamilyOutcome with fn to_json(self) {
  let document : Json = {
    "status": Json(self.status),
    "job": Json(self.job),
    "family_count": Json(self.family_count),
    "probes": Json(self.probes),
    "families": Json(self.families),
  }
  if document is Object(fields) {
    if self.total_cost is Some(tc) {
      fields["total_cost"] = Json(tc)
    }
    if self.plan is Some(plan) {
      fields["plan"] = Json(plan)
    }
  }
  document
}

///|
pub impl ToJson for FeederChurn with fn to_json(self) {
  {
    "feeder": Json(self.feeder),
    "loads": Json(self.loads),
    "unloads": Json(self.unloads),
    "jobs_required": Json(self.jobs_required),
    "steps_mounted": Json(self.steps_mounted),
    "cost": Json(self.cost),
  }
}

///|
pub impl ToJson for StepAudit with fn to_json(self) {
  {
    "step": Json(self.step),
    "job": Json(self.job),
    "loads": Json(self.loads),
    "unloads": Json(self.unloads),
    "cost": Json(self.cost),
    "active_slots": Json(self.active_slots),
    "idle_slots": Json(self.idle_slots),
    "free_slots": Json(self.free_slots),
  }
}

///|
pub impl ToJson for PlanAudit with fn to_json(self) {
  {
    "total_cost": Json(self.total_cost),
    "no_retain_cost": Json(self.no_retain_cost),
    "retention_savings": Json(self.retention_savings),
    "total_loads": Json(self.total_loads),
    "total_unloads": Json(self.total_unloads),
    "zero_change_steps": Json(self.zero_change_steps),
    "peak_occupied_slots": Json(self.peak_occupied_slots),
    "available_slots": Json(self.available_slots),
    "steps": Json(self.steps),
    "feeder_churn": Json(self.feeder_churn),
  }
}

///|
pub impl ToJson for PlanComparison with fn to_json(self) {
  {
    "baseline_cost": Json(self.baseline_cost),
    "candidate_cost": Json(self.candidate_cost),
    "saved_cost": Json(self.saved_cost),
    "baseline_actions": Json(self.baseline_actions),
    "candidate_actions": Json(self.candidate_actions),
    "saved_actions": Json(self.saved_actions),
    "baseline_zero_change_steps": Json(self.baseline_zero_change_steps),
    "candidate_zero_change_steps": Json(self.candidate_zero_change_steps),
  }
}

///|
pub impl ToJson for BankSplitReport with fn to_json(self) {
  let document : Json = {
    "status": Json(self.status),
    "job": Json(self.job),
    "left_slots": Json(self.left_slots),
    "right_slots": Json(self.right_slots),
    "left_actions": Json(self.left_actions),
    "right_actions": Json(self.right_actions),
    "left_cost": Json(self.left_cost),
    "right_cost": Json(self.right_cost),
    "static_left_feeders": Json(self.static_left_feeders),
    "static_right_feeders": Json(self.static_right_feeders),
    "probes": Json(self.probes),
  }
  if document is Object(fields) {
    if self.unsplit_cost is Some(uc) {
      fields["unsplit_cost"] = Json(uc)
    }
    if self.split_cost is Some(sc) {
      fields["split_cost"] = Json(sc)
    }
    if self.boundary_penalty is Some(bp) {
      fields["boundary_penalty"] = Json(bp)
    }
    if self.plan is Some(p) {
      fields["plan"] = Json(p)
    }
  }
  document
}

///|
pub impl @json.FromJson for ReelSpec with fn from_json(value, path) {
  let fields = json_fields(value, path)
  {
    feeder: required_field(fields, "feeder", path),
    capacity: required_field(fields, "capacity", path),
    initial_remaining: required_field(fields, "initial_remaining", path),
    splice_weight: required_field(fields, "splice_weight", path),
  }
}

///|
pub impl ToJson for ReelSpec with fn to_json(self) {
  {
    "feeder": Json(self.feeder),
    "capacity": Json(self.capacity),
    "initial_remaining": Json(self.initial_remaining),
    "splice_weight": Json(self.splice_weight),
  }
}

///|
pub impl @json.FromJson for PartDemand with fn from_json(value, path) {
  let fields = json_fields(value, path)
  {
    feeder: required_field(fields, "feeder", path),
    per_board: required_field(fields, "per_board", path),
  }
}

///|
pub impl ToJson for PartDemand with fn to_json(self) {
  { "feeder": Json(self.feeder), "per_board": Json(self.per_board) }
}

///|
pub impl @json.FromJson for JobDemand with fn from_json(value, path) {
  let fields = json_fields(value, path)
  {
    job: required_field(fields, "job", path),
    boards: required_field(fields, "boards", path),
    placements: required_field(fields, "placements", path),
  }
}

///|
pub impl ToJson for JobDemand with fn to_json(self) {
  {
    "job": Json(self.job),
    "boards": Json(self.boards),
    "placements": Json(self.placements),
  }
}

///|
pub impl ToJson for SpliceEvent with fn to_json(self) {
  {
    "step": Json(self.step),
    "job": Json(self.job),
    "feeder": Json(self.feeder),
    "slot": Json(self.slot),
    "trigger_board": Json(self.trigger_board),
    "splices_in_job": Json(self.splices_in_job),
    "splice_cost": Json(self.splice_cost),
    "remaining_after_job": Json(self.remaining_after_job),
  }
}

///|
pub impl ToJson for FeederReelSummary with fn to_json(self) {
  {
    "feeder": Json(self.feeder),
    "capacity": Json(self.capacity),
    "initial_remaining": Json(self.initial_remaining),
    "consumed_parts": Json(self.consumed_parts.to_double()),
    "splices": Json(self.splices),
    "splice_cost": Json(self.splice_cost),
    "ending_remaining": Json(self.ending_remaining),
  }
}

///|
pub impl ToJson for ReelPlanReport with fn to_json(self) {
  {
    "changeover_cost": Json(self.changeover_cost),
    "total_splices": Json(self.total_splices),
    "total_splice_cost": Json(self.total_splice_cost),
    "grand_total_cost": Json(self.grand_total_cost),
    "total_boards": Json(self.total_boards.to_double()),
    "total_placements": Json(self.total_placements.to_double()),
    "events": Json(self.events),
    "feeders": Json(self.feeders),
  }
}

///|
pub impl ToJson for BenchmarkSummary with fn to_json(self) {
  {
    "iterations": Json(self.iterations),
    "total_verifications": Json(self.total_verifications),
    "openpnp_optimal_cost": Json(self.openpnp_optimal_cost),
    "dense_ktns_cost": Json(self.dense_ktns_cost),
    "dag_16job_sequenced_cost": Json(self.dag_16job_sequenced_cost),
    "repair_cost": Json(self.repair_cost),
    "bank_split_cost": Json(self.bank_split_cost),
    "total_splices": Json(self.total_splices),
  }
}
