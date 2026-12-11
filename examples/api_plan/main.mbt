///|
fn main {
  let raw =
    #|{"schema":1,"slots":3,"blocked":[],"feeders":[{"id":"0402-R","width":1,"starts":[],"load":3,"unload":2,"locked":false},{"id":"USB-C","width":2,"starts":[1],"load":3,"unload":2,"locked":false}],"initial":[0,0],"jobs":[{"id":"logic","need":["0402-R"]},{"id":"io","need":["0402-R","USB-C"]}]}
  let s = @shift.decode_shift(raw) catch { _ => abort("invalid shift sample") }
  let result = @shift.solve(s) catch { _ => abort("unable to plan sample") }
  let encoded = @shift.encode_plan(result.plan.unwrap()).stringify()
  let verified = @shift.verify(s, @shift.decode_plan(encoded)) catch {
    _ => abort("unable to replay sample")
  }
  guard result.status == "optimal" && verified.cost is Some(6) else {
    abort("sample result differs from expected optimal cost")
  }
  println("schema=1 jobs=2 optimal_cost=6 replay=ok")
}
