///|
fn main {
  let feeders : Array[@shift.Feeder] = [
    { id: "C100N", width: 1, starts: [], load: 3, unload: 2, locked: false, },
    { id: "R10K", width: 1, starts: [], load: 3, unload: 2, locked: false, },
    { id: "R4K7", width: 1, starts: [], load: 3, unload: 2, locked: false, },
    { id: "LDO", width: 1, starts: [], load: 4, unload: 2, locked: false, },
    { id: "ESD", width: 1, starts: [], load: 4, unload: 2, locked: false, },
    { id: "LED", width: 1, starts: [], load: 2, unload: 1, locked: false, },
    { id: "XTAL", width: 1, starts: [], load: 5, unload: 3, locked: false, },
    { id: "SW", width: 1, starts: [], load: 5, unload: 3, locked: false, },
    { id: "USBC", width: 2, starts: [1, 3], load: 8, unload: 5, locked: false, },
    {
      id: "RJ45",
      width: 3,
      starts: [5, 8],
      load: 10,
      unload: 6,
      locked: false,
    },
    { id: "IND", width: 2, starts: [9, 11], load: 7, unload: 4, locked: false, },
    { id: "CAL", width: 1, starts: [12], load: 9, unload: 9, locked: true, },
  ]
  let s : @shift.Shift = {
    slots: 12,
    blocked: [],
    feeders,
    initial: [1, 2, 3, 4, 5, 6, 7, 8, 0, 0, 0, 12],
    jobs: [
      {
        id: "dense-init",
        need: ["C100N", "R10K", "R4K7", "LDO", "ESD", "LED", "XTAL", "SW"],
      },
      { id: "eth-gateway", need: ["C100N", "R10K", "USBC", "RJ45"], },
      { id: "power-io", need: ["C100N", "LDO", "USBC", "IND"], },
      { id: "eth-repeat", need: ["C100N", "R10K", "RJ45", "XTAL"], },
    ],
  }
  let ktns_res = @shift.ktns(s) catch { _ => abort("ktns failed") }
  let quick_res = @shift.quick(s) catch { _ => abort("quick failed") }
  let ktns_plan = ktns_res.plan.unwrap()
  let quick_plan = quick_res.plan.unwrap()
  let cmp = @shift.compare_plans(s, quick_plan, ktns_plan) catch {
    _ => abort("compare_plans failed")
  }
  let audit = @shift.audit_plan(s, ktns_plan) catch {
    _ => abort("audit_plan failed")
  }
  guard ktns_res.status == "feasible" &&
    audit.available_slots == 12 &&
    cmp.candidate_cost == ktns_plan.cost else {
    abort("ktns verification mismatch")
  }
  println(
    "status=\{ktns_res.status} ktns_cost=\{ktns_plan.cost} quick_cost=\{quick_plan.cost} retention_saved=\{audit.retention_savings}",
  )
}
