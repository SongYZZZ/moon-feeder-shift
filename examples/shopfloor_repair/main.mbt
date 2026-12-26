///|
fn main {
  let raw =
    #|{
    #|  "schema": 1,
    #|  "slots": 6,
    #|  "blocked": [],
    #|  "feeders": [
    #|    {"id": "R10K", "width": 1, "starts": [], "load": 2, "unload": 1, "locked": false},
    #|    {"id": "C100N", "width": 1, "starts": [], "load": 2, "unload": 1, "locked": false},
    #|    {"id": "USBC", "width": 2, "starts": [2, 4], "load": 6, "unload": 3, "locked": false},
    #|    {"id": "FLASH", "width": 1, "starts": [], "load": 3, "unload": 2, "locked": false},
    #|    {"id": "CAL", "width": 1, "starts": [6], "load": 9, "unload": 9, "locked": true}
    #|  ],
    #|  "initial": [1, 0, 2, 0, 6],
    #|  "jobs": [
    #|    {"id": "step1-usb", "need": ["R10K", "USBC"]},
    #|    {"id": "step2-core", "need": ["R10K", "C100N"]},
    #|    {"id": "step3-usb", "need": ["R10K", "USBC", "FLASH"]},
    #|    {"id": "step4-final", "need": ["C100N", "USBC"]}
    #|  ]
    #|}
  let s = @shift.decode_shift(raw) catch { _ => abort("bad shift") }
  let base = @shift.solve(s) catch { _ => abort("solve failed") }
  let base_plan = base.plan.unwrap()
  // Slot 2 jams right before step 3 while USBC[2..3] is mounted there
  let rep = @shift.repair_plan(s, base_plan, 3, [2]) catch {
    _ => abort("repair_plan failed")
  }
  let rep_plan = rep.plan.unwrap()
  let verified = @shift.verify(s, rep_plan) catch {
    _ => abort("repaired plan failed verify")
  }
  let ascii = @shift.render_rack_ascii(s, rep_plan) catch {
    _ => abort("render_rack_ascii failed")
  }
  guard rep.status == "optimal" &&
    rep.evicted_feeders == ["USBC"] &&
    rep_plan.steps[0].to_json() == base_plan.steps[0].to_json() &&
    rep_plan.steps[1].to_json() == base_plan.steps[1].to_json() &&
    verified.cost == rep.repaired_cost &&
    ascii.contains("Rack Map") else {
    abort("repair invariant violated")
  }
  println(
    "status=\{rep.status} evicted=\{rep.evicted_feeders.length()} orig=\{rep.original_cost} repaired=\{rep_plan.cost} replay=ok",
  )
}
