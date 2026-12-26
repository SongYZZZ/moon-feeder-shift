///|
fn main {
  let raw_shift =
    #|{
    #|  "schema": 1,
    #|  "slots": 4,
    #|  "blocked": [],
    #|  "feeders": [
    #|    {"id": "R10K", "width": 1, "starts": [], "load": 2, "unload": 1, "locked": false},
    #|    {"id": "MCU-A", "width": 3, "starts": [1, 2], "load": 9, "unload": 6, "locked": false},
    #|    {"id": "MOD-B", "width": 3, "starts": [1, 2], "load": 9, "unload": 6, "locked": false},
    #|    {"id": "FLASH", "width": 1, "starts": [], "load": 3, "unload": 2, "locked": false}
    #|  ],
    #|  "initial": [0, 0, 0, 0],
    #|  "jobs": [
    #|    {"id": "A-Top", "need": ["R10K", "MCU-A"]},
    #|    {"id": "B-Top", "need": ["R10K", "MOD-B"]},
    #|    {"id": "A-2-Top", "need": ["R10K", "MCU-A"]},
    #|    {"id": "A-Bottom", "need": ["R10K", "FLASH"]},
    #|    {"id": "B-2-Top", "need": ["R10K", "MOD-B"]}
    #|  ]
    #|}
  let raw_prec =
    #|[{"before": "A-Top", "after": "A-Bottom"}]
  let s = @shift.decode_shift(raw_shift) catch { _ => abort("bad shift") }
  let prec = @shift.decode_precedences(raw_prec) catch {
    _ => abort("bad precedences")
  }
  let res = @shift.optimize_sequence(s, precedences=prec) catch {
    _ => abort("sequence failed")
  }
  let reordered = @shift.reorder_shift(s, res.order) catch {
    _ => abort("reorder failed")
  }
  let plan = res.plan.unwrap()
  let verified = @shift.verify(reordered, plan) catch {
    _ => abort("verify failed")
  }
  let fixed = res.fixed_cost.unwrap()
  let best = res.best_cost.unwrap()
  let saved = res.saved_cost.unwrap()
  guard res.status == "optimal" &&
    saved > 0 &&
    fixed - best == saved &&
    verified.cost == Some(best) else {
    abort("sequence optimization did not improve alternating batch")
  }
  println(
    "status=\{res.status} fixed=\{fixed} best=\{best} saved=\{saved} replay=ok",
  )
}
