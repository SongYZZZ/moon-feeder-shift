///|
fn main {
  let raw =
    #|{
    #|  "schema": 1,
    #|  "slots": 4,
    #|  "blocked": [],
    #|  "feeders": [
    #|    {"id": "R10K", "width": 1, "starts": [], "load": 2, "unload": 1, "locked": false},
    #|    {"id": "C100N", "width": 1, "starts": [], "load": 2, "unload": 1, "locked": false},
    #|    {"id": "LED", "width": 1, "starts": [], "load": 2, "unload": 1, "locked": false},
    #|    {"id": "MCU", "width": 2, "starts": [], "load": 6, "unload": 4, "locked": false},
    #|    {"id": "PWR", "width": 2, "starts": [], "load": 6, "unload": 4, "locked": false}
    #|  ],
    #|  "initial": [0, 0, 0, 0, 0],
    #|  "jobs": [
    #|    {"id": "sensor-v1", "need": ["R10K", "C100N"]},
    #|    {"id": "sensor-v2", "need": ["R10K", "MCU"]},
    #|    {"id": "sensor-v3", "need": ["C100N", "MCU"]},
    #|    {"id": "driver-v1", "need": ["R10K", "PWR"]},
    #|    {"id": "driver-v2", "need": ["LED", "PWR"]},
    #|    {"id": "driver-v3", "need": ["R10K", "LED", "PWR"]}
    #|  ]
    #|}
  let s = @shift.decode_shift(raw) catch { _ => abort("bad shift") }
  let fam = @shift.cluster_families(s) catch {
    _ => abort("cluster_families failed")
  }
  let plan = fam.plan.unwrap()
  let verified = @shift.verify(s, plan) catch { _ => abort("verify failed") }
  let audit = @shift.audit_plan(s, plan) catch { _ => abort("audit failed") }
  guard fam.status == "optimal" &&
    fam.family_count == 2 &&
    audit.zero_change_steps == 4 &&
    verified.cost == fam.total_cost else {
    abort(
      "expected 2 zero-internal-changeover families with 4 zero-change steps",
    )
  }
  println(
    "status=\{fam.status} families=\{fam.family_count} zero_change_steps=\{audit.zero_change_steps} cost=\{plan.cost} replay=ok",
  )
}
