///|
/// Enumerate just the mandatory occupants. The transition later fills idle space.
priv struct Catalog {
  rows : Array[Array[Int32]]
  mut probes : Int32
  mut limited : Bool
}

///|
fn patterns(
  s : Shift,
  j : Job,
  budget : Int32,
  first_only~ : Bool = false,
  prefer~ : Array[Int32]? = None,
) -> Catalog {
  let out : Catalog = { rows: [], probes: 0, limited: false, }
  let taken = Array::make(s.slots + 1, false)
  let pos = Array::make(s.feeders.length(), 0)
  let order : Array[Int32] = []
  for i, f in s.feeders {
    if f.locked {
      pos[i] = s.initial[i]
      for k in pos[i]..<(pos[i] + f.width) {
        taken[k] = true
      }
    } else if j.need.contains(f.id) {
      order.push(i)
    }
  }
  let previous_owner = Array::make(s.slots + 1, -1)
  if prefer is Some(previous) {
    for i, p in previous {
      if p > 0 {
        for k in p..<(p + s.feeders[i].width) {
          previous_owner[k] = i
        }
      }
    }
  }
  let valid = s.feeders.mapi((i, f) => {
    let a = []
    for x in 1..<(s.slots + 1) {
      if fits(s, i, x) {
        a.push(x)
      }
    }
    if prefer is Some(previous) {
      let ranked : Array[Array[Int32]] = [[], [], []]
      for p in a {
        if p == previous[i] {
          ranked[0].push(p)
          continue
        }
        let mut rank = 1
        for k in p..<(p + f.width) {
          if previous_owner[k] >= 0 && previous_owner[k] != i {
            rank = 2
            break
          }
        }
        ranked[rank].push(p)
      }
      [..ranked[0], ..ranked[1], ..ranked[2]]
    } else {
      a
    }
  })
  order.sort_by((a, b) => valid[a].length().compare(valid[b].length()))
  fn visit(depth : Int32) -> Unit {
    if depth == order.length() {
      if out.rows.length() >= 4096 {
        out.limited = true
        return
      }
      out.rows.push(pos.copy())
      return
    }
    let i = order[depth]
    let w = s.feeders[i].width
    for p in valid[i] {
      if out.probes >= budget {
        out.limited = true
        return
      }
      out.probes += 1
      let mut free = true
      for k in p..<(p + w) {
        if taken[k] {
          free = false
          break
        }
      }
      if !free {
        continue
      }
      pos[i] = p
      for k in p..<(p + w) {
        taken[k] = true
      }
      visit(depth + 1)
      if out.limited || (first_only && !out.rows.is_empty()) {
        return
      }
      for k in p..<(p + w) {
        taken[k] = false
      }
      pos[i] = 0
    }
  }
  visit(0)
  out
}

///|
/// Return every mandatory placement within the enumeration cap.
pub fn arrangements(
  s : Shift,
  job : Int32,
) -> Array[Array[Int32]] raise InputError {
  validate(s)
  if job < 0 || job >= s.jobs.length() {
    raise Invalid("job index out of range")
  }
  let c = patterns(s, s.jobs[job], 1000000)
  if c.limited {
    raise Invalid("enumeration limit")
  }
  c.rows
}
