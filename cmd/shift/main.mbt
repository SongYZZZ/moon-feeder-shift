///|
suberror Usage {
  Usage(String)
}

///|
const VERSION : String = "0.1.3"

///|
let help : String =
  #|  solve SHIFT.json [BUDGET]
  #|  quick SHIFT.json [BUDGET]
  #|  greedy SHIFT.json
  #|  verify SHIFT.json PLAN.json
  #|  sheet SHIFT.json PLAN.json
  #|  diagnose SHIFT.json JOB [BUDGET]
  #|Exit 0 success, 1 infeasible or rejected plan, 2 input error, 3 search limit.
  #|

///|
async fn read_json(path : String) -> String {
  if @fs.kind(path) != Regular {
    raise Usage("input must be a regular file")
  }
  let file = @fs.open(path, mode=ReadOnly)
  defer file.close()
  let size = file.size()
  if file.kind() != Regular || size < 0L || size > 1048576L {
    raise Usage("input must be a regular file of at most 1048576 bytes")
  }
  let bytes = file.read_exactly_at(size.to_int(), position=0L)
  if file.size() != size {
    raise Usage("input size changed during read")
  }
  @utf8.decode(bytes, ignore_bom=true)
}

///|
fn read_budget(token : String) -> Int32 raise Usage {
  if token.is_empty() || token.length() > 7 {
    raise Usage("use a budget in 1..2000000")
  }
  let mut budget = 0
  for c in token {
    match c {
      '0'..<='9' => budget = budget * 10 + c.to_int() - '0'.to_int()
      _ => raise Usage("budget must be an integer")
    }
  }
  if budget < 1 || budget > 2000000 {
    raise Usage("use a budget in 1..2000000")
  }
  budget
}

///|
async fn write(value : Json) -> Unit {
  @io.Writer::write(@stdio.stdout, value.stringify(indent=2) + "\n")
}

///|
fn sheet(s : @feeder_shift.Shift, p : @feeder_shift.Plan) -> String {
  let out = StringBuilder()
  out.write_string("Total cost: \{p.cost} (input weights)\n")
  for i, step in p.steps {
    out.write_string("\n\{i+1}. \{step.job} (cost \{step.cost})\n")
    if step.actions.is_empty() {
      out.write_string("   No change\n")
    }
    for n, a in step.actions {
      out.write_string("   \{n+1}. \{a.kind} \{a.feeder} at slot \{a.slot}\n")
    }
    out.write_string("   Mounted after change:")
    for index, pos in step.positions {
      if pos > 0 {
        let f = s.feeders[index]
        out.write_string(" \{f.id}[\{pos}..\{pos+f.width-1}]")
      }
    }
    out.write_char('\n')
  }
  out.to_string()
}

///|
async fn write_plan(result : @feeder_shift.Outcome) -> Int32 {
  match result.plan {
    Some(plan) => {
      write(@feeder_shift.encode_plan(plan))
      0
    }
    None => {
      write(result.to_json())
      if result.status == "infeasible" {
        1
      } else {
        3
      }
    }
  }
}

///|
async fn run(args : Array[String]) -> Int32 {
  match args {
    [] | ["-h" | "--help" | "help"] => {
      @io.Writer::write(@stdio.stdout, "MoonFeederShift \{VERSION}\n" + help)
      0
    }
    ["-v" | "-V" | "--version" | "version"] => {
      @io.Writer::write(@stdio.stdout, VERSION + "\n")
      0
    }
    ["solve" | "quick", path] | ["solve" | "quick", path, _] => {
      let budget = if args.length() == 3 {
        read_budget(args[2])
      } else {
        500000
      }
      let s = @feeder_shift.decode_shift(read_json(path))
      let result = if args[0] == "solve" {
        @feeder_shift.solve(s, budget~)
      } else {
        @feeder_shift.quick(s, budget~)
      }
      write_plan(result)
    }
    ["greedy", path] => {
      let s = @feeder_shift.decode_shift(read_json(path))
      let result = @feeder_shift.greedy_outcome(s)
      write_plan(result)
    }
    ["verify" | "sheet", path, plan_path] => {
      let s = @feeder_shift.decode_shift(read_json(path))
      let p = @feeder_shift.decode_plan(read_json(plan_path))
      let result = @feeder_shift.verify(s, p)
      if result.finding is Some(_) {
        write(result.to_json())
        1
      } else {
        if args[0] == "verify" {
          write(result.to_json())
        } else {
          @io.Writer::write(@stdio.stdout, sheet(s, p))
        }
        0
      }
    }
    ["diagnose", path, job] | ["diagnose", path, job, _] => {
      let budget = if args.length() == 4 {
        read_budget(args[3])
      } else {
        500000
      }
      let s = @feeder_shift.decode_shift(read_json(path))
      let mut index = -1
      for i, j in s.jobs {
        if j.id == job {
          index = i
          break
        }
      }
      if index < 0 {
        raise Usage("job id was not found in the input")
      }
      let d = @feeder_shift.diagnose(s, index, budget~)
      write(d.to_json())
      match d.status {
        "feasible" => 0
        "infeasible" => 1
        _ => 3
      }
    }
    _ => raise Usage("invalid command or arguments; see --help")
  }
}

///|
async fn run_cli() -> Unit {
  let args = @env.args()
  let code = run(args[1:].to_owned()) catch {
    error => {
      let detail = match error {
        Usage(message) => message
        @feeder_shift.Invalid(message) => message
        _ => error.to_string()
      }
      @io.Writer::write(
        @stdio.stderr,
        ({ "code": Json("input_error"), "detail": Json(detail) } : Json).stringify() +
        "\n",
      ) catch {
        _ => ()
      }
      2
    }
  }
  if code != 0 {
    @sys.exit(code)
  }
}

///|
fn main {
  @async.run_async_main(run_cli)
}
