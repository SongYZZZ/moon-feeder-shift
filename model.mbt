///|
/// One physical feeder. Starts are 1-based. An empty list permits all starts.
pub(all) struct Feeder {
  id : String
  width : Int32
  starts : Array[Int32]
  load : Int32
  unload : Int32
  locked : Bool
} derive(@json.FromJson, ToJson)

///|
/// All listed feeders must be present. Other feeders may stay on the rack.
pub(all) struct Job {
  id : String
  need : Array[String]
} derive(@json.FromJson, ToJson)

///|
/// Positions follow feeder declaration order. Zero means off the rack.
pub(all) struct Shift {
  slots : Int32
  blocked : Array[Int32]
  feeders : Array[Feeder]
  initial : Array[Int32]
  jobs : Array[Job]
} derive(@json.FromJson, ToJson)

///|
pub suberror InputError {
  Invalid(String)
} derive(@debug.Debug)

///|
fn identifier(s : String) -> Bool {
  if s.length() < 1 || s.length() > 48 {
    return false
  }
  for c in s {
    match c {
      'a'..<='z' | 'A'..<='Z' | '0'..<='9' | '_' | '-' | '.' => ()
      _ => return false
    }
  }
  true
}

///|
fn fits(s : Shift, i : Int32, p : Int32) -> Bool {
  let f = s.feeders[i]
  if p < 1 || p > s.slots - f.width + 1 {
    return false
  }
  if !f.starts.is_empty() && !f.starts.contains(p) {
    return false
  }
  for x in p..<(p + f.width) {
    if s.blocked.contains(x) {
      return false
    }
  }
  true
}

///|
/// Check static geometry, keys, weights and all references before planning.
pub fn validate(s : Shift) -> Unit raise InputError {
  if s.slots < 1 ||
    s.slots > 64 ||
    s.feeders.length() < 1 ||
    s.feeders.length() > 32 ||
    s.jobs.length() < 1 ||
    s.jobs.length() > 64 ||
    s.initial.length() != s.feeders.length() {
    raise Invalid(
      "expected 1..64 slots/jobs and 1..32 feeders with matching initial positions",
    )
  }
  let used = Array::make(s.slots + 1, false)
  for b in s.blocked {
    if b < 1 || b > s.slots || used[b] {
      raise Invalid("invalid or repeated blocked slot \{b}")
    }
    used[b] = true
  }
  let ids = []
  for i, f in s.feeders {
    if !identifier(f.id) || ids.contains(f.id) {
      raise Invalid("invalid or repeated feeder at index \{i}")
    }
    ids.push(f.id)
    if f.width < 1 ||
      f.width > s.slots ||
      f.load < 1 ||
      f.unload < 1 ||
      f.load > 100000 ||
      f.unload > 100000 {
      raise Invalid("\{f.id}: width or cost out of range")
    }
    let seen = []
    for p in f.starts {
      if p < 1 || p > s.slots - f.width + 1 || seen.contains(p) {
        raise Invalid("\{f.id}: invalid start \{p}")
      }
      seen.push(p)
    }
    let p = s.initial[i]
    if p == 0 && !f.locked {
      continue
    }
    if !fits(s, i, p) {
      raise Invalid("\{f.id}: illegal initial start \{p}")
    }
    for x in p..<(p + f.width) {
      if used[x] {
        raise Invalid("\{f.id}: initial collision at \{x}")
      }
      used[x] = true
    }
  }
  let jobs = []
  for j in s.jobs {
    if !identifier(j.id) || jobs.contains(j.id) || j.need.is_empty() {
      raise Invalid("bad job id or empty requirement")
    }
    jobs.push(j.id)
    let seen = []
    for id in j.need {
      if !ids.contains(id) || seen.contains(id) {
        raise Invalid("\{j.id}: unknown or repeated \{id}")
      }
      seen.push(id)
    }
  }
}

///|
pub extend Feeder with ToJson::{to_json}

///|
pub extend Feeder with @json.FromJson::{from_json}

///|
pub extend Job with ToJson::{to_json}

///|
pub extend Job with @json.FromJson::{from_json}

///|
pub extend Shift with ToJson::{to_json}

///|
pub extend Shift with @json.FromJson::{from_json}

///|
pub extend InputError with @debug.Debug::{to_repr}
