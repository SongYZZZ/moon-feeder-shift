///|
fn main {
  let raw_shift =
    #|{
    #|  "schema": 1,
    #|  "slots": 8,
    #|  "blocked": [],
    #|  "feeders": [
    #|    {"id": "R10K", "width": 1, "starts": [], "load": 2, "unload": 1, "locked": false},
    #|    {"id": "C100N", "width": 1, "starts": [], "load": 2, "unload": 1, "locked": false},
    #|    {"id": "USBC", "width": 2, "starts": [3, 4, 6], "load": 6, "unload": 4, "locked": false},
    #|    {"id": "QFN32", "width": 2, "starts": [5, 7], "load": 6, "unload": 4, "locked": false},
    #|    {"id": "CAL", "width": 1, "starts": [1], "load": 8, "unload": 8, "locked": true}
    #|  ],
    #|  "initial": [2, 3, 4, 0, 1],
    #|  "jobs": [
    #|    {"id": "usb-top", "need": ["R10K", "C100N", "USBC"]},
    #|    {"id": "mcu-top", "need": ["R10K", "C100N", "QFN32"]},
    #|    {"id": "combo-bot", "need": ["R10K", "USBC", "QFN32"]}
    #|  ]
    #|}
  let raw_reels =
    #|{
    #|  "schema": 1,
    #|  "reels": [
    #|    {"feeder": "R10K", "capacity": 500, "initial_remaining": 150, "splice_weight": 4},
    #|    {"feeder": "C100N", "capacity": 500, "initial_remaining": 400, "splice_weight": 4},
    #|    {"feeder": "USBC", "capacity": 100, "initial_remaining": 30, "splice_weight": 8},
    #|    {"feeder": "QFN32", "capacity": 200, "initial_remaining": 200, "splice_weight": 6}
    #|  ],
    #|  "demands": [
    #|    {"job": "usb-top", "boards": 40, "placements": [{"feeder": "R10K", "per_board": 5}, {"feeder": "C100N", "per_board": 4}, {"feeder": "USBC", "per_board": 1}]},
    #|    {"job": "mcu-top", "boards": 50, "placements": [{"feeder": "R10K", "per_board": 6}, {"feeder": "C100N", "per_board": 3}, {"feeder": "QFN32", "per_board": 1}]},
    #|    {"job": "combo-bot", "boards": 30, "placements": [{"feeder": "R10K", "per_board": 4}, {"feeder": "USBC", "per_board": 2}, {"feeder": "QFN32", "per_board": 1}]}
    #|  ]
    #|}
  let s = @shift.decode_shift(raw_shift) catch { _ => abort("bad shift") }
  // Notice USBC initially occupies [4..5], straddling Left Cart (1..4) and Right Cart (5..8)!
  // plan_bank_split unloads USBC from slot 4 and relocates it cleanly onto Right Cart [6..7].
  let split = @shift.plan_bank_split(s, 4) catch {
    _ => abort("plan_bank_split failed")
  }
  let split_plan = split.plan.unwrap()
  let verified = @shift.verify(s, split_plan) catch {
    _ => abort("split plan failed verify")
  }
  let (reels, demands) = @shift.decode_reel_input(raw_reels) catch {
    _ => abort("bad reels json")
  }
  let reel_report = @shift.plan_reel_splices(s, split_plan, reels, demands) catch {
    _ => abort("plan_reel_splices failed")
  }
  guard verified.cost == split.split_cost &&
    split.static_left_feeders.contains("CAL") &&
    split.static_left_feeders.contains("R10K") &&
    reel_report.total_splices > 0 &&
    reel_report.grand_total_cost ==
    split_plan.cost + reel_report.total_splice_cost else {
    abort("dual bank or reel splice invariant failed")
  }
  println(
    "status=\{split.status} split_cost=\{split_plan.cost} static_left=\{split.static_left_feeders.length()} splices=\{reel_report.total_splices} grand=\{reel_report.grand_total_cost}",
  )
}
