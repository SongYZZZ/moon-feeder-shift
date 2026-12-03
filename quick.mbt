///|
/// Select a feasible placement for each job in turn, preferring to
/// keep existing starts and to load into vacant slots. Never claims optimality.
pub fn quick(s : Shift, budget~ : Int32 = 500000) -> Outcome raise InputError {
  validate(s)
  if budget < 1 || budget > 2000000 {
    raise Invalid("budget outside 1..2000000")
  }
  let mut previous = s.initial
  let steps = []
  let mut probes = 0
  let mut cost = 0
  for job in s.jobs {
    let options = patterns(
      s,
      job,
      budget - probes,
      first_only=true,
      prefer=Some(previous),
    )
    probes += options.probes
    if options.limited || options.rows.is_empty() {
      return {
        status: if options.limited {
          "limit"
        } else {
          "infeasible"
        },
        job: job.id,
        probes,
        edges: steps.length(),
        states: steps.length() + 1,
        plan: None,
      }
    }
    let placed = retain(s, previous, options.rows[0])
    let step = change(s, job, previous, placed)
    steps.push(step)
    cost += step.cost
    previous = placed
  }
  {
    status: "feasible",
    job: "",
    probes,
    edges: steps.length(),
    states: steps.length() + 1,
    plan: Some({ steps, cost, }),
  }
}
