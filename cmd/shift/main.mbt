///|
suberror Usage {
  Usage(String)
}

///|
const VERSION : String = "0.3.0"

///|
let help : String =
  #|  solve SHIFT.json [BUDGET]
  #|  quick SHIFT.json [BUDGET]
  #|  ktns SHIFT.json [BUDGET]
  #|  greedy SHIFT.json
  #|  sequence SHIFT.json [PRECEDENCES.json|-] [BUDGET]
  #|  repair SHIFT.json PLAN.json FROM_STEP BLOCKED_CSV [BUDGET]
  #|  families SHIFT.json [BUDGET]
  #|  split-banks SHIFT.json LEFT_SLOTS [BUDGET]
  #|  reel-plan SHIFT.json PLAN.json REELS.json
  #|  bench [ITERATIONS]
  #|  verify SHIFT.json PLAN.json
  #|  sheet SHIFT.json PLAN.json
  #|  audit SHIFT.json PLAN.json
  #|  rack-map SHIFT.json PLAN.json
  #|  diagnose SHIFT.json JOB [BUDGET]
  #|  import-openpnp BOARD_NAME BOARD.xml [SLOTS] [CATALOG.json]
  #|  import-csv BOARD_NAME PNP.csv [SLOTS] [CATALOG.json]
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
fn read_positive_int(
  token : String,
  low : Int32,
  high : Int32,
  label : String,
) -> Int32 raise Usage {
  if token.is_empty() || token.length() > 7 {
    raise Usage("use a \{label} in \{low}..\{high}")
  }
  let mut value = 0
  for c in token {
    match c {
      '0'..<='9' => value = value * 10 + c.to_int() - '0'.to_int()
      _ => raise Usage("\{label} must be an integer")
    }
  }
  if value < low || value > high {
    raise Usage("use a \{label} in \{low}..\{high}")
  }
  value
}

///|
fn read_budget(token : String) -> Int32 raise Usage {
  read_positive_int(token, 1, 2000000, "budget")
}

///|
fn read_slot_csv(token : String) -> Array[Int32] raise Usage {
  if token.is_empty() {
    raise Usage("blocked slot CSV must not be empty")
  }
  let out : Array[Int32] = []
  let mut part = StringBuilder()
  for c in token {
    if c == ',' {
      out.push(read_positive_int(part.to_string(), 1, 64, "slot"))
      part = StringBuilder()
    } else {
      part.write_char(c)
    }
  }
  out.push(read_positive_int(part.to_string(), 1, 64, "slot"))
  out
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
    ["solve" | "quick" | "ktns", path]
    | ["solve" | "quick" | "ktns", path, _] => {
      let budget = if args.length() == 3 {
        read_budget(args[2])
      } else {
        500000
      }
      let s = @feeder_shift.decode_shift(read_json(path))
      let result = if args[0] == "solve" {
        @feeder_shift.solve(s, budget~)
      } else if args[0] == "quick" {
        @feeder_shift.quick(s, budget~)
      } else {
        @feeder_shift.ktns(s, budget~)
      }
      write_plan(result)
    }
    ["greedy", path] => {
      let s = @feeder_shift.decode_shift(read_json(path))
      let result = @feeder_shift.greedy_outcome(s)
      write_plan(result)
    }
    ["sequence", path] | ["sequence", path, _] | ["sequence", path, _, _] => {
      let s = @feeder_shift.decode_shift(read_json(path))
      let precedences = if args.length() >= 3 && args[2] != "-" {
        @feeder_shift.decode_precedences(read_json(args[2]))
      } else {
        []
      }
      let budget = if args.length() == 4 {
        read_budget(args[3])
      } else {
        500000
      }
      let out = @feeder_shift.sequence_shift(s, precedences~, budget~)
      write(out.to_json())
      match out.plan {
        Some(_) => 0
        None => if out.status == "infeasible" { 1 } else { 3 }
      }
    }
    ["split-banks", path, left_tok] | ["split-banks", path, left_tok, _] => {
      let s = @feeder_shift.decode_shift(read_json(path))
      let left_slots = if s.slots < 2 {
        raise Usage("split-banks requires a shift with at least 2 slots")
      } else {
        read_positive_int(left_tok, 1, s.slots - 1, "left_slots")
      }
      let budget = if args.length() == 4 {
        read_budget(args[3])
      } else {
        500000
      }
      let out = @feeder_shift.plan_bank_split(s, left_slots, budget~)
      write(out.to_json())
      match out.plan {
        Some(_) => 0
        None => if out.status == "infeasible" { 1 } else { 3 }
      }
    }
    ["reel-plan", path, plan_path, reels_path] => {
      let s = @feeder_shift.decode_shift(read_json(path))
      let p = @feeder_shift.decode_plan(read_json(plan_path))
      let (reels, demands) = @feeder_shift.decode_reel_input(
        read_json(reels_path),
      )
      let check = @feeder_shift.verify(s, p)
      if check.finding is Some(_) {
        write(check.to_json())
        1
      } else {
        let out = @feeder_shift.plan_reel_splices(s, p, reels, demands)
        write(out.to_json())
        0
      }
    }
    ["bench"] | ["bench", _] => {
      let iterations = if args.length() == 2 {
        read_positive_int(args[1], 1, 500, "iterations")
      } else {
        20
      }
      let t0 = @env.now()
      let summary = @feeder_shift.run_benchmark_suite(iterations~)
      let t1 = @env.now()
      let elapsed_ms = if t1 >= t0 { (t1 - t0).to_int() } else { 0 }
      let payload = summary.to_json()
      if payload is Object(fields) {
        fields["elapsed_ms"] = Json(elapsed_ms)
      }
      write(payload)
      0
    }
    ["repair", path, plan_path, step_tok, blocked_tok]
    | ["repair", path, plan_path, step_tok, blocked_tok, _] => {
      let s = @feeder_shift.decode_shift(read_json(path))
      let p = @feeder_shift.decode_plan(read_json(plan_path))
      let from_step = read_positive_int(
        step_tok,
        1,
        s.jobs.length(),
        "from_step",
      )
      let newly_blocked = read_slot_csv(blocked_tok)
      let budget = if args.length() == 6 {
        read_budget(args[5])
      } else {
        500000
      }
      let out = @feeder_shift.repair_plan(
        s,
        p,
        from_step,
        newly_blocked,
        budget~,
      )
      write(out.to_json())
      match out.plan {
        Some(_) => 0
        None => if out.status == "infeasible" { 1 } else { 3 }
      }
    }
    ["families", path] | ["families", path, _] => {
      let budget = if args.length() == 3 {
        read_budget(args[2])
      } else {
        500000
      }
      let s = @feeder_shift.decode_shift(read_json(path))
      let out = @feeder_shift.cluster_families(s, budget~)
      write(out.to_json())
      match out.plan {
        Some(_) => 0
        None => if out.status == "infeasible" { 1 } else { 3 }
      }
    }
    ["verify" | "sheet" | "audit" | "rack-map", path, plan_path] => {
      let s = @feeder_shift.decode_shift(read_json(path))
      let p = @feeder_shift.decode_plan(read_json(plan_path))
      let result = @feeder_shift.verify(s, p)
      if result.finding is Some(_) {
        write(result.to_json())
        1
      } else {
        if args[0] == "verify" {
          write(result.to_json())
        } else if args[0] == "sheet" {
          @io.Writer::write(@stdio.stdout, sheet(s, p))
        } else if args[0] == "audit" {
          write(@feeder_shift.audit_plan(s, p).to_json())
        } else {
          @io.Writer::write(
            @stdio.stdout,
            @feeder_shift.render_rack_ascii(s, p),
          )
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
    ["import-openpnp" | "import-csv", board_name, src_path]
    | ["import-openpnp" | "import-csv", board_name, src_path, _]
    | ["import-openpnp" | "import-csv", board_name, src_path, _, _] => {
      let slots = if args.length() >= 4 {
        read_positive_int(args[3], 1, 64, "slots")
      } else {
        16
      }
      let catalog = if args.length() == 5 {
        @feeder_shift.decode_catalog(read_json(args[4]))
      } else {
        []
      }
      let raw = read_json(src_path)
      let extracts = if args[0] == "import-openpnp" {
        @feeder_shift.parse_openpnp_board_xml(board_name, raw)
      } else {
        @feeder_shift.parse_pnp_csv(board_name, raw)
      }
      let bundle = @feeder_shift.build_shift_from_extracts(
        slots,
        [],
        extracts,
        catalog~,
      )
      write(@feeder_shift.encode_shift(bundle.shift))
      0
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
