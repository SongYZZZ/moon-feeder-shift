///|
const DOCUMENT_LIMIT : Int32 = 1048576

///|
fn parse_document(text : String) -> Json raise InputError {
  if text.length() > DOCUMENT_LIMIT {
    raise Invalid("JSON exceeds 1048576 code units")
  }
  check_document_depth(text)
  @json.parse(text, reject_duplicate_keys=true, preserve_number_repr=true) catch {
    e => raise Invalid("JSON syntax: " + e.to_string())
  }
}

///|
fn object_fields(
  value : Json,
  keys : Array[String],
  context : String,
) -> Map[String, Json] raise InputError {
  guard value is Object(fields) else {
    raise Invalid(context + " must be an object")
  }
  if fields.length() != keys.length() {
    raise Invalid(context + " has missing or unknown fields")
  }
  for key in keys {
    if fields.get(key) is None {
      raise Invalid(context + " is missing " + key)
    }
  }
  fields
}

///|
fn list(
  value : Json,
  max : Int32,
  context : String,
) -> Array[Json] raise InputError {
  guard value is Array(items) && items.length() <= max else {
    raise Invalid("\{context} must be an array of at most \{max} elements")
  }
  items
}

///|
fn check_number(value : Json, context : String) -> Unit raise InputError {
  if value is Number(n, repr=Some(token)) &&
    !token.contains_char('.') &&
    !token.contains_char('e') &&
    !token.contains_char('E') &&
    n >= -2147483648.0 &&
    n <= 2147483647.0 {
    return
  }
  raise Invalid(context + " must be an Int32 integer token")
}

///|
fn check_numbers(
  value : Json,
  max : Int32,
  context : String,
) -> Unit raise InputError {
  for x in list(value, max, context) {
    check_number(x, context)
  }
}

///|
fn check_schema(value : Json) -> Unit raise InputError {
  check_number(value, "schema")
  guard value is Number(1.0, ..) else { raise Invalid("expected schema 1") }
}

///|
/// Decode a schema 1 input. Unknown fields and duplicate keys are errors.
pub fn decode_shift(text : String) -> Shift raise InputError {
  let value = parse_document(text)
  let doc = object_fields(
    value,
    ["schema", "slots", "blocked", "feeders", "initial", "jobs"],
    "shift",
  )
  check_schema(doc["schema"])
  check_number(doc["slots"], "slots")
  check_numbers(doc["blocked"], 64, "blocked")
  check_numbers(doc["initial"], 32, "initial")
  for item in list(doc["feeders"], 32, "feeders") {
    let f = object_fields(
      item,
      ["id", "width", "starts", "load", "unload", "locked"],
      "feeder",
    )
    check_number(f["width"], "width")
    check_number(f["load"], "load")
    check_number(f["unload"], "unload")
    check_numbers(f["starts"], 64, "starts")
  }
  for item in list(doc["jobs"], 64, "jobs") {
    let j = object_fields(item, ["id", "need"], "job")
    ignore(list(j["need"], 32, "need"))
  }
  let s : Shift = @json.from_json(value) catch {
    e => raise Invalid("shift field type: " + e.to_string())
  }
  validate(s)
  s
}

///|
/// Decode the output of encode_plan or an operator-edited sheet.
pub fn decode_plan(text : String) -> Plan raise InputError {
  let value = parse_document(text)
  let doc = object_fields(value, ["schema", "steps", "cost"], "plan")
  check_schema(doc["schema"])
  check_number(doc["cost"], "total cost")
  for item in list(doc["steps"], 64, "steps") {
    let step = object_fields(
      item,
      ["job", "positions", "actions", "cost"],
      "step",
    )
    check_numbers(step["positions"], 32, "positions")
    check_number(step["cost"], "step cost")
    for a in list(step["actions"], 64, "actions") {
      let operation = object_fields(a, ["kind", "feeder", "slot"], "action")
      check_number(operation["slot"], "slot")
    }
  }
  @json.from_json(value) catch {
    e => raise Invalid("plan field type: " + e.to_string())
  }
}

///|
/// Produce the schema 1 JSON representation for sharing and replay.
pub fn encode_plan(plan : Plan) -> Json {
  { "schema": Json(1), "steps": Json(plan.steps), "cost": Json(plan.cost) }
}

///|
/// Produce the schema 1 JSON representation of a validated `Shift`.
pub fn encode_shift(s : Shift) -> Json {
  {
    "schema": Json(1),
    "slots": Json(s.slots),
    "blocked": Json(s.blocked),
    "feeders": Json(s.feeders),
    "initial": Json(s.initial),
    "jobs": Json(s.jobs),
  }
}

///|
/// Decode precedence constraints from either a JSON array or `{"schema": 1, "precedences": [...]}`.
pub fn decode_precedences(text : String) -> Array[Precedence] raise InputError {
  let value = parse_document(text)
  let arr_json = match value {
    Array(_) => value
    Object(_) => {
      let doc = object_fields(value, ["schema", "precedences"], "precedences")
      check_schema(doc["schema"])
      doc["precedences"]
    }
    _ => raise Invalid("precedences must be an array or schema 1 object")
  }
  for item in list(arr_json, 256, "precedences") {
    ignore(object_fields(item, ["before", "after"], "precedence"))
  }
  @json.from_json(arr_json) catch {
    e => raise Invalid("precedence field type: " + e.to_string())
  }
}

///|
/// Decode a physical feeder catalog JSON array (`Array[CatalogItem]`).
pub fn decode_catalog(text : String) -> Array[CatalogItem] raise InputError {
  let value = parse_document(text)
  let allowed = [
    "part_id", "feeder_id", "tape_mm", "width", "starts", "load", "unload", "locked",
    "initial_slot",
  ]
  for item in list(value, 128, "catalog") {
    guard item is Object(fields) else {
      raise Invalid("catalog entry must be an object")
    }
    if fields.get("part_id") is None {
      raise Invalid("catalog entry is missing part_id")
    }
    for key, v in fields {
      if !allowed.contains(key) {
        raise Invalid("catalog entry has unknown field " + key)
      }
      if key == "tape_mm" ||
        key == "width" ||
        key == "load" ||
        key == "unload" ||
        key == "initial_slot" {
        check_number(v, key)
      } else if key == "starts" {
        check_numbers(v, 64, "starts")
      }
    }
  }
  @json.from_json(value) catch {
    e => raise Invalid("catalog field type: " + e.to_string())
  }
}

///|
/// Decode a `schema = 1` component reel specification and per-job placement demand JSON document.
pub fn decode_reel_input(
  text : String,
) -> (Array[ReelSpec], Array[JobDemand]) raise InputError {
  let value = parse_document(text)
  let doc = object_fields(value, ["schema", "reels", "demands"], "reel_input")
  check_schema(doc["schema"])
  for item in list(doc["reels"], 32, "reels") {
    let r = object_fields(
      item,
      ["feeder", "capacity", "initial_remaining", "splice_weight"],
      "reel",
    )
    check_number(r["capacity"], "capacity")
    check_number(r["initial_remaining"], "initial_remaining")
    check_number(r["splice_weight"], "splice_weight")
  }
  for item in list(doc["demands"], 64, "demands") {
    let d = object_fields(item, ["job", "boards", "placements"], "demand")
    check_number(d["boards"], "boards")
    for p in list(d["placements"], 32, "placements") {
      let pf = object_fields(p, ["feeder", "per_board"], "placement")
      check_number(pf["per_board"], "per_board")
    }
  }
  let reels : Array[ReelSpec] = @json.from_json(doc["reels"]) catch {
    e => raise Invalid("reels field type: " + e.to_string())
  }
  let demands : Array[JobDemand] = @json.from_json(doc["demands"]) catch {
    e => raise Invalid("demands field type: " + e.to_string())
  }
  (reels, demands)
}
