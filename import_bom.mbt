///|
/// A precedence constraint requiring `before` to execute strictly earlier than `after`.
pub(all) struct Precedence {
  before : String
  after : String
}

///|
pub extend Precedence with ToJson::{to_json}

///|
pub extend Precedence with @json.FromJson::{from_json}

///|
/// Extracted component placement summary for one board side (`Top` or `Bottom`).
pub(all) struct BoardExtract {
  board : String
  side : String
  total_rows : Int32
  placed_rows : Int32
  skipped_rows : Int32
  unique_parts : Array[String]
}

///|
pub extend BoardExtract with ToJson::{to_json}

///|
pub extend BoardExtract with @json.FromJson::{from_json}

///|
/// Physical feeder catalog entry mapping a BOM `part_id` to rack geometry and weights.
pub(all) struct CatalogItem {
  part_id : String
  feeder_id : String
  tape_mm : Int32
  width : Int32
  starts : Array[Int32]
  load : Int32
  unload : Int32
  locked : Bool
  initial_slot : Int32
}

///|
pub extend CatalogItem with ToJson::{to_json}

///|
pub extend CatalogItem with @json.FromJson::{from_json}

///|
/// Complete `Shift` constructed from board placement files together with traceability metadata.
pub(all) struct BomShiftBundle {
  shift : Shift
  boards : Array[BoardExtract]
  part_to_feeder : Array[(String, String)]
  precedences : Array[Precedence]
}

///|
pub extend BomShiftBundle with ToJson::{to_json}

///|
/// Map standard EIA-481 carrier tape width (mm) to physical 8mm-pitch rack slot span.
pub fn tape_mm_to_slot_width(tape_mm : Int32) -> Int32 raise InputError {
  match tape_mm {
    8 => 1
    12 | 16 => 2
    24 => 3
    32 | 44 => 4
    48 | 56 => 5
    _ => raise Invalid("unsupported EIA-481 carrier tape width \{tape_mm}mm")
  }
}

///|
fn sanitize_id(raw : String) -> String {
  let sb = StringBuilder()
  for c in raw {
    match c {
      'a'..<='z' | 'A'..<='Z' | '0'..<='9' | '_' | '-' | '.' => sb.write_char(c)
      ' ' | '/' | ':' | ',' | ';' | '+' => sb.write_char('_')
      _ => ()
    }
  }
  let s = sb.to_string()
  if s.is_empty() {
    "item"
  } else if s.length() > 44 {
    s[:44].to_owned()
  } else {
    s
  }
}

///|
fn ascii_lower(s : String) -> String {
  let sb = StringBuilder()
  for c in s {
    if c >= 'A' && c <= 'Z' {
      sb.write_char((c.to_int() + 32).to_char().unwrap())
    } else {
      sb.write_char(c)
    }
  }
  sb.to_string()
}

///|
fn trim_ascii_ws(s : String) -> String {
  let chars : Array[Char] = []
  for c in s {
    chars.push(c)
  }
  let mut start = 0
  let mut end = chars.length()
  while start < end &&
        (
          chars[start] == ' ' ||
          chars[start] == '\t' ||
          chars[start] == '\r' ||
          chars[start] == '\n'
        ) {
    start += 1
  }
  while end > start &&
        (
          chars[end - 1] == ' ' ||
          chars[end - 1] == '\t' ||
          chars[end - 1] == '\r' ||
          chars[end - 1] == '\n'
        ) {
    end -= 1
  }
  let sb = StringBuilder()
  for i in start..<end {
    sb.write_char(chars[i])
  }
  sb.to_string()
}

///|
fn normalize_board_side(raw : String) -> String raise InputError {
  let low = ascii_lower(trim_ascii_ws(raw))
  if low == "top" ||
    low == "f.cu" ||
    low == "toplayer" ||
    low == "top_layer" ||
    low == "front" ||
    low == "t" {
    "Top"
  } else if low == "bottom" ||
    low == "b.cu" ||
    low == "bottomlayer" ||
    low == "bottom_layer" ||
    low == "back" ||
    low == "bot" ||
    low == "b" {
    "Bottom"
  } else {
    raise Invalid("unrecognized PCB side '\{raw}' (expected Top or Bottom)")
  }
}

///|
fn decode_xml_entities(raw : String) -> String raise InputError {
  if !raw.contains_char('&') {
    return raw
  }
  let chars : Array[Char] = []
  for c in raw {
    chars.push(c)
  }
  let sb = StringBuilder()
  let mut i = 0
  while i < chars.length() {
    if chars[i] != '&' {
      sb.write_char(chars[i])
      i += 1
      continue
    }
    let mut semi = i + 1
    while semi < chars.length() && chars[semi] != ';' && semi - i <= 12 {
      semi += 1
    }
    if semi >= chars.length() || chars[semi] != ';' {
      raise Invalid("unterminated XML entity in attribute value")
    }
    let ent_sb = StringBuilder()
    for k in (i + 1)..<semi {
      ent_sb.write_char(chars[k])
    }
    let ent = ent_sb.to_string()
    if ent == "amp" {
      sb.write_char('&')
    } else if ent == "lt" {
      sb.write_char('<')
    } else if ent == "gt" {
      sb.write_char('>')
    } else if ent == "quot" {
      sb.write_char('"')
    } else if ent == "apos" {
      sb.write_char('\'')
    } else if ent.length() >= 2 && ent.has_prefix("#") {
      let mut code = 0
      if ent.has_prefix("#x") || ent.has_prefix("#X") {
        if ent.length() < 3 {
          raise Invalid("empty hex XML character entity")
        }
        for k in 2..<ent.length() {
          let ch = chars[i + 1 + k]
          let d = if ch >= '0' && ch <= '9' {
            ch.to_int() - '0'.to_int()
          } else if ch >= 'a' && ch <= 'f' {
            10 + ch.to_int() - 'a'.to_int()
          } else if ch >= 'A' && ch <= 'F' {
            10 + ch.to_int() - 'A'.to_int()
          } else {
            raise Invalid("invalid hex digit in XML entity")
          }
          code = (code << 4) | d
        }
      } else {
        for k in 1..<ent.length() {
          let ch = chars[i + 1 + k]
          if ch < '0' || ch > '9' {
            raise Invalid("invalid decimal digit in XML entity")
          }
          code = code * 10 + (ch.to_int() - '0'.to_int())
        }
      }
      match code.to_char() {
        Some(c) => sb.write_char(c)
        None => raise Invalid("XML numeric entity out of Unicode scalar range")
      }
    } else {
      raise Invalid("unsupported XML entity '&\{ent};'")
    }
    i = semi + 1
  }
  sb.to_string()
}

///|
fn is_xml_name_char(c : Char) -> Bool {
  (c >= 'a' && c <= 'z') ||
  (c >= 'A' && c <= 'Z') ||
  (c >= '0' && c <= '9') ||
  c == '_' ||
  c == '-' ||
  c == ':' ||
  c == '.'
}

///|
fn has_prefix_at(chars : Array[Char], pos : Int32, pat : String) -> Bool {
  let pchars : Array[Char] = []
  for c in pat {
    pchars.push(c)
  }
  if pos + pchars.length() > chars.length() {
    return false
  }
  for k in 0..<pchars.length() {
    if chars[pos + k] != pchars[k] {
      return false
    }
  }
  true
}

///|
/// Parse an OpenPnP `.board.xml` document in pure MoonBit, extracting required
/// `type="Place"` placements grouped deterministically by `(Top, Bottom)`.
pub fn parse_openpnp_board_xml(
  board_name : String,
  xml : String,
) -> Array[BoardExtract] raise InputError {
  let clean_board = sanitize_id(trim_ascii_ws(board_name))
  if !identifier(clean_board) || trim_ascii_ws(board_name).is_empty() {
    raise Invalid("invalid board name '\{board_name}'")
  }
  if xml.length() > DOCUMENT_LIMIT {
    raise Invalid("XML exceeds 1048576 code units")
  }
  let chars : Array[Char] = []
  for c in xml {
    chars.push(c)
  }
  let n = chars.length()
  let mut pos = 0
  if n > 0 && chars[0].to_int() == 0xFEFF {
    pos = 1
  }
  let stack : Array[String] = []
  let mut saw_root = false
  let mut in_placements = 0
  let mut top_total = 0
  let mut top_placed = 0
  let mut top_skipped = 0
  let top_parts : Array[String] = []
  let mut bot_total = 0
  let mut bot_placed = 0
  let mut bot_skipped = 0
  let bot_parts : Array[String] = []

  while pos < n {
    if chars[pos] != '<' {
      pos += 1
      continue
    }
    if has_prefix_at(chars, pos, "<!--") {
      pos += 4
      let mut closed = false
      while pos + 2 < n {
        if chars[pos] == '-' && chars[pos + 1] == '-' && chars[pos + 2] == '>' {
          pos += 3
          closed = true
          break
        }
        pos += 1
      }
      if !closed {
        raise Invalid("unterminated XML comment")
      }
      continue
    }
    if has_prefix_at(chars, pos, "<![CDATA[") {
      pos += 9
      let mut closed = false
      while pos + 2 < n {
        if chars[pos] == ']' && chars[pos + 1] == ']' && chars[pos + 2] == '>' {
          pos += 3
          closed = true
          break
        }
        pos += 1
      }
      if !closed {
        raise Invalid("unterminated XML CDATA section")
      }
      continue
    }
    if has_prefix_at(chars, pos, "<?") {
      pos += 2
      let mut closed = false
      while pos + 1 < n {
        if chars[pos] == '?' && chars[pos + 1] == '>' {
          pos += 2
          closed = true
          break
        }
        pos += 1
      }
      if !closed {
        raise Invalid("unterminated XML processing instruction")
      }
      continue
    }
    if has_prefix_at(chars, pos, "<!") {
      raise Invalid("XML DOCTYPE/entity declarations are rejected")
    }
    if pos + 1 < n && chars[pos + 1] == '/' {
      pos += 2
      let name_sb = StringBuilder()
      while pos < n && is_xml_name_char(chars[pos]) {
        name_sb.write_char(chars[pos])
        pos += 1
      }
      let close_name = name_sb.to_string()
      while pos < n &&
            (
              chars[pos] == ' ' ||
              chars[pos] == '\t' ||
              chars[pos] == '\r' ||
              chars[pos] == '\n'
            ) {
        pos += 1
      }
      if close_name.is_empty() || pos >= n || chars[pos] != '>' {
        raise Invalid("malformed XML closing tag")
      }
      pos += 1
      if stack.is_empty() || stack[stack.length() - 1] != close_name {
        raise Invalid("mismatched XML closing tag '</\{close_name}>'")
      }
      if close_name == "placements" {
        in_placements -= 1
      }
      ignore(stack.pop())
      continue
    }
    // Start or self-closing tag
    pos += 1
    let name_sb = StringBuilder()
    while pos < n && is_xml_name_char(chars[pos]) {
      name_sb.write_char(chars[pos])
      pos += 1
    }
    let tag_name = name_sb.to_string()
    if tag_name.is_empty() {
      raise Invalid("expected XML element name after '<'")
    }
    saw_root = true
    let attrs : Map[String, String] = Map([])
    let mut self_closing = false
    while pos < n {
      while pos < n &&
            (
              chars[pos] == ' ' ||
              chars[pos] == '\t' ||
              chars[pos] == '\r' ||
              chars[pos] == '\n'
            ) {
        pos += 1
      }
      if pos >= n {
        raise Invalid("unterminated XML start tag '<\{tag_name}'")
      }
      if chars[pos] == '>' {
        pos += 1
        break
      }
      if chars[pos] == '/' {
        if pos + 1 >= n || chars[pos + 1] != '>' {
          raise Invalid("expected '/>' in self-closing tag '<\{tag_name}'")
        }
        self_closing = true
        pos += 2
        break
      }
      let attr_sb = StringBuilder()
      while pos < n && is_xml_name_char(chars[pos]) {
        attr_sb.write_char(chars[pos])
        pos += 1
      }
      let attr_name = attr_sb.to_string()
      if attr_name.is_empty() {
        raise Invalid("invalid attribute in '<\{tag_name}>'")
      }
      while pos < n &&
            (
              chars[pos] == ' ' ||
              chars[pos] == '\t' ||
              chars[pos] == '\r' ||
              chars[pos] == '\n'
            ) {
        pos += 1
      }
      if pos >= n || chars[pos] != '=' {
        raise Invalid("expected '=' after attribute '\{attr_name}'")
      }
      pos += 1
      while pos < n &&
            (
              chars[pos] == ' ' ||
              chars[pos] == '\t' ||
              chars[pos] == '\r' ||
              chars[pos] == '\n'
            ) {
        pos += 1
      }
      if pos >= n || (chars[pos] != '"' && chars[pos] != '\'') {
        raise Invalid("expected quoted value for attribute '\{attr_name}'")
      }
      let quote = chars[pos]
      pos += 1
      let val_sb = StringBuilder()
      let mut closed_quote = false
      while pos < n {
        if chars[pos] == quote {
          pos += 1
          closed_quote = true
          break
        }
        val_sb.write_char(chars[pos])
        pos += 1
      }
      if !closed_quote {
        raise Invalid("unterminated attribute value for '\{attr_name}'")
      }
      if attrs.get(attr_name) is Some(_) {
        raise Invalid("duplicate XML attribute '\{attr_name}'")
      }
      attrs[attr_name] = decode_xml_entities(val_sb.to_string())
    }

    if tag_name == "placement" && in_placements > 0 {
      let side_raw = match attrs.get("side") {
        Some(v) => v
        None => "Top"
      }
      let side = normalize_board_side(side_raw)
      let ptype = match attrs.get("type") {
        Some(v) => trim_ascii_ws(v)
        None => "Place"
      }
      let enabled = match attrs.get("enabled") {
        Some(v) => ascii_lower(trim_ascii_ws(v)) != "false"
        None => true
      }
      let place = enabled && (ptype == "Place" || ascii_lower(ptype) == "place")
      if side == "Top" {
        top_total += 1
        if place {
          let part_raw = match attrs.get("part-id") {
            Some(v) => trim_ascii_ws(v)
            None => ""
          }
          if part_raw.is_empty() {
            raise Invalid("OpenPnP placement missing non-empty part-id")
          }
          top_placed += 1
          if !top_parts.contains(part_raw) {
            top_parts.push(part_raw)
          }
        } else {
          top_skipped += 1
        }
      } else {
        bot_total += 1
        if place {
          let part_raw = match attrs.get("part-id") {
            Some(v) => trim_ascii_ws(v)
            None => ""
          }
          if part_raw.is_empty() {
            raise Invalid("OpenPnP placement missing non-empty part-id")
          }
          bot_placed += 1
          if !bot_parts.contains(part_raw) {
            bot_parts.push(part_raw)
          }
        } else {
          bot_skipped += 1
        }
      }
    }

    if !self_closing {
      if stack.length() >= 32 {
        raise Invalid("XML element nesting exceeds 32 levels")
      }
      stack.push(tag_name)
      if tag_name == "placements" {
        in_placements += 1
      }
    }
  }
  if !saw_root || !stack.is_empty() {
    raise Invalid("incomplete or unbalanced XML document")
  }
  top_parts.sort_by((a, b) => a.compare(b))
  bot_parts.sort_by((a, b) => a.compare(b))
  let out : Array[BoardExtract] = []
  if !top_parts.is_empty() {
    out.push({
      board: clean_board,
      side: "Top",
      total_rows: top_total,
      placed_rows: top_placed,
      skipped_rows: top_skipped,
      unique_parts: top_parts,
    })
  }
  if !bot_parts.is_empty() {
    out.push({
      board: clean_board,
      side: "Bottom",
      total_rows: bot_total,
      placed_rows: bot_placed,
      skipped_rows: bot_skipped,
      unique_parts: bot_parts,
    })
  }
  if out.is_empty() {
    raise Invalid("board '\{clean_board}' has no active Place records")
  }
  out
}

///|
fn split_csv_records(text : String) -> Array[Array[String]] raise InputError {
  if text.length() > DOCUMENT_LIMIT {
    raise Invalid("CSV exceeds 1048576 code units")
  }
  let chars : Array[Char] = []
  for c in text {
    chars.push(c)
  }
  let n = chars.length()
  let mut i = 0
  if n > 0 && chars[0].to_int() == 0xFEFF {
    i = 1
  }
  let rows : Array[Array[String]] = []
  let mut cur_row : Array[String] = []
  let mut field = StringBuilder()
  let mut in_quotes = false
  let mut at_field_start = true

  while i < n {
    let c = chars[i]
    if in_quotes {
      if c == '"' {
        if i + 1 < n && chars[i + 1] == '"' {
          field.write_char('"')
          i += 2
        } else {
          in_quotes = false
          at_field_start = false
          i += 1
        }
      } else {
        field.write_char(c)
        i += 1
      }
    } else if c == '"' {
      if !at_field_start && !trim_ascii_ws(field.to_string()).is_empty() {
        raise Invalid("unexpected quote inside unquoted CSV field")
      }
      field = StringBuilder()
      in_quotes = true
      at_field_start = false
      i += 1
    } else if c == ',' {
      cur_row.push(trim_ascii_ws(field.to_string()))
      field = StringBuilder()
      at_field_start = true
      i += 1
    } else if c == '\r' || c == '\n' {
      if c == '\r' && i + 1 < n && chars[i + 1] == '\n' {
        i += 2
      } else {
        i += 1
      }
      let last = trim_ascii_ws(field.to_string())
      field = StringBuilder()
      at_field_start = true
      if !(cur_row.is_empty() && (last.is_empty() || last.has_prefix("#"))) {
        cur_row.push(last)
        if !cur_row[0].has_prefix("#") {
          rows.push(cur_row)
        }
      }
      cur_row = []
    } else {
      field.write_char(c)
      at_field_start = false
      i += 1
    }
  }
  if in_quotes {
    raise Invalid("unterminated quoted field in CSV")
  }
  let tail = trim_ascii_ws(field.to_string())
  if !cur_row.is_empty() || (!tail.is_empty() && !tail.has_prefix("#")) {
    cur_row.push(tail)
    if !cur_row[0].has_prefix("#") {
      rows.push(cur_row)
    }
  }
  rows
}

///|
fn find_column(headers : Array[String], aliases : Array[String]) -> Int32 {
  for idx, h in headers {
    let low = ascii_lower(h)
    if aliases.contains(low) {
      return idx
    }
  }
  -1
}

///|
/// Parse a KiCad / JLCPCB / Altium Pick-and-Place CSV document into per-side `BoardExtract` records.
pub fn parse_pnp_csv(
  board_name : String,
  csv : String,
) -> Array[BoardExtract] raise InputError {
  let clean_board = sanitize_id(trim_ascii_ws(board_name))
  if !identifier(clean_board) || trim_ascii_ws(board_name).is_empty() {
    raise Invalid("invalid board name '\{board_name}'")
  }
  let rows = split_csv_records(csv)
  if rows.length() < 2 {
    raise Invalid(
      "CSV must include a header row and at least one placement row",
    )
  }
  let headers = rows[0]
  let part_col = find_column(headers, [
    "part_id", "part-id", "part", "val", "value", "comment", "mpn",
  ])
  let pkg_col = find_column(headers, ["package", "footprint"])
  let side_col = find_column(headers, ["side", "layer"])
  let mount_col = find_column(headers, [
    "mount", "type", "dnp", "status", "enabled",
  ])
  if part_col < 0 {
    raise Invalid("CSV header missing part/value/comment column")
  }

  let mut top_total = 0
  let mut top_placed = 0
  let mut top_skipped = 0
  let top_parts : Array[String] = []
  let mut bot_total = 0
  let mut bot_placed = 0
  let mut bot_skipped = 0
  let bot_parts : Array[String] = []

  for r in 1..<rows.length() {
    let row = rows[r]
    if row.length() != headers.length() {
      raise Invalid(
        "CSV row \{r + 1} has \{row.length()} columns, expected \{headers.length()}",
      )
    }
    let side = if side_col >= 0 {
      normalize_board_side(row[side_col])
    } else {
      "Top"
    }
    let mut active = true
    if mount_col >= 0 {
      let mv = ascii_lower(row[mount_col])
      if mv == "dnp" ||
        mv == "no" ||
        mv == "false" ||
        mv == "0" ||
        mv == "ignore" ||
        mv == "fiducial" ||
        mv == "exclude" {
        active = false
      }
    }
    let raw_val = row[part_col]
    if ascii_lower(raw_val) == "fiducial" || ascii_lower(raw_val) == "dnp" {
      active = false
    }
    let part_key = if pkg_col >= 0 &&
      !row[pkg_col].is_empty() &&
      !raw_val.contains(row[pkg_col]) {
      row[pkg_col] + "-" + raw_val
    } else {
      raw_val
    }
    if side == "Top" {
      top_total += 1
      if active {
        if part_key.is_empty() {
          raise Invalid("CSV row \{r + 1} has empty part identifier")
        }
        top_placed += 1
        if !top_parts.contains(part_key) {
          top_parts.push(part_key)
        }
      } else {
        top_skipped += 1
      }
    } else {
      bot_total += 1
      if active {
        if part_key.is_empty() {
          raise Invalid("CSV row \{r + 1} has empty part identifier")
        }
        bot_placed += 1
        if !bot_parts.contains(part_key) {
          bot_parts.push(part_key)
        }
      } else {
        bot_skipped += 1
      }
    }
  }

  top_parts.sort_by((a, b) => a.compare(b))
  bot_parts.sort_by((a, b) => a.compare(b))
  let out : Array[BoardExtract] = []
  if !top_parts.is_empty() {
    out.push({
      board: clean_board,
      side: "Top",
      total_rows: top_total,
      placed_rows: top_placed,
      skipped_rows: top_skipped,
      unique_parts: top_parts,
    })
  }
  if !bot_parts.is_empty() {
    out.push({
      board: clean_board,
      side: "Bottom",
      total_rows: bot_total,
      placed_rows: bot_placed,
      skipped_rows: bot_skipped,
      unique_parts: bot_parts,
    })
  }
  if out.is_empty() {
    raise Invalid("CSV board '\{clean_board}' has no active placements")
  }
  out
}

///|
fn infer_default_width(part_id : String) -> Int32 {
  let up = ascii_lower(part_id)
  if up.contains("usb") ||
    up.contains("conn") ||
    up.contains("qfp") ||
    up.contains("soic-16") ||
    up.contains("inductor") {
    2
  } else if up.contains("module") || up.contains("bga") || up.contains("shield") {
    3
  } else {
    1
  }
}

///|
/// Build a validated `Shift` and automatic `Top -> Bottom` board precedences from
/// extracted placement records and an optional physical feeder catalog.
pub fn build_shift_from_extracts(
  slots : Int32,
  blocked : Array[Int32],
  extracts : Array[BoardExtract],
  catalog~ : Array[CatalogItem] = [],
) -> BomShiftBundle raise InputError {
  if extracts.is_empty() {
    raise Invalid("at least one BoardExtract is required")
  }
  let cat_map : Map[String, CatalogItem] = Map([])
  for item in catalog {
    if item.part_id.is_empty() {
      raise Invalid("catalog entry has empty part_id")
    }
    if cat_map.get(item.part_id) is Some(_) {
      raise Invalid("duplicate catalog entry for part '\{item.part_id}'")
    }
    cat_map[item.part_id] = item
  }

  let all_parts : Array[String] = []
  for ex in extracts {
    if ex.unique_parts.is_empty() {
      raise Invalid(
        "board extract '\{ex.board}-\{ex.side}' has no required parts",
      )
    }
    for p in ex.unique_parts {
      if !all_parts.contains(p) {
        all_parts.push(p)
      }
    }
  }
  all_parts.sort_by((a, b) => a.compare(b))
  if all_parts.length() > 32 {
    raise Invalid(
      "extracted \{all_parts.length()} unique parts, exceeding 32-feeder rack model limit",
    )
  }

  let feeders : Array[Feeder] = []
  let initial : Array[Int32] = []
  let part_to_feeder : Array[(String, String)] = []
  let part_fid : Map[String, String] = Map([])
  let used_fids : Array[String] = []

  for idx, part in all_parts {
    match cat_map.get(part) {
      Some(c) => {
        let fid = if c.feeder_id.is_empty() {
          "F" + (if idx + 1 < 10 { "0" } else { "" }) + (idx + 1).to_string()
        } else {
          c.feeder_id
        }
        if used_fids.contains(fid) {
          raise Invalid("duplicate feeder_id '\{fid}' in BOM mapping")
        }
        used_fids.push(fid)
        let w = if c.width > 0 {
          c.width
        } else {
          tape_mm_to_slot_width(c.tape_mm)
        }
        feeders.push({
          id: fid,
          width: w,
          starts: c.starts.copy(),
          load: if c.load > 0 {
            c.load
          } else {
            3 * w
          },
          unload: if c.unload > 0 {
            c.unload
          } else {
            2 * w
          },
          locked: c.locked,
        })
        initial.push(c.initial_slot)
        part_to_feeder.push((part, fid))
        part_fid[part] = fid
      }
      None => {
        let base_id = sanitize_id(part)
        let fid = if identifier(base_id) && !used_fids.contains(base_id) {
          base_id
        } else {
          "F" + (if idx + 1 < 10 { "0" } else { "" }) + (idx + 1).to_string()
        }
        used_fids.push(fid)
        let w = infer_default_width(part)
        feeders.push({
          id: fid,
          width: w,
          starts: [],
          load: 3 * w,
          unload: 2 * w,
          locked: false,
        })
        initial.push(0)
        part_to_feeder.push((part, fid))
        part_fid[part] = fid
      }
    }
  }

  let jobs : Array[Job] = []
  let board_top_job : Map[String, String] = Map([])
  let precedences : Array[Precedence] = []
  for ex in extracts {
    let side = normalize_board_side(ex.side)
    let jid = sanitize_id(ex.board + "-" + side)
    let need : Array[String] = []
    for p in ex.unique_parts {
      let fid = part_fid[p]
      if !need.contains(fid) {
        need.push(fid)
      }
    }
    jobs.push({ id: jid, need, })
    if side == "Top" {
      board_top_job[ex.board] = jid
    } else if board_top_job.get(ex.board) is Some(top_jid) {
      precedences.push({ before: top_jid, after: jid, })
    }
  }

  let shift : Shift = {
    slots,
    blocked: blocked.copy(),
    feeders,
    initial,
    jobs,
  }
  validate(shift)
  { shift, boards: extracts.copy(), part_to_feeder, precedences, }
}
