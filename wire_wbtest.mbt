///|
fn raw_sample() -> String {
  let doc = sample().to_json()
  guard doc is Object(fields) else { abort("expected object") }
  fields["schema"] = Json(1)
  doc.stringify()
}

///|
test "schema 1 shift and plan round trip independently" {
  let s = decode_shift(raw_sample())
  let p = solve(s).plan.unwrap()
  assert_eq(verify(s, decode_plan(encode_plan(p).stringify())).cost, Some(6))
}

///|
test "duplicate keys not silently replaced" {
  let got = Some(
    decode_plan("{\"schema\":1,\"steps\":[],\"cost\":0,\"cost\":1}"),
  ) catch {
    _ => None
  }
  assert_true(got is None)
}

///|
test "non-integral notation and integer overflow fail at decoding" {
  for token in ["0.0", "0e1", "2147483648", "-2147483649", "1e900"] {
    let result = Some(
      decode_plan("{\"schema\":1,\"steps\":[],\"cost\":" + token + "}"),
    ) catch {
      _ => None
    }
    assert_true(result is None)
  }
}

///|
test "strict schema, unknown field and shape checks" {
  for
    text in [
      "{\"schema\":2,\"steps\":[],\"cost\":1}", "{\"schema\":1,\"steps\":[],\"extra\":1,\"cost\":1}",
      "{\"schema\":1,\"steps\":0,\"cost\":1}", "{\"schema\":1,\"steps\":[{\"job\":\"j\",\"positions\":[],\"actions\":[],\"wrong\":5}],\"cost\":1}",
    ] {
    let result = Some(decode_plan(text)) catch { _ => None }
    assert_true(result is None)
  }
}

///|
test "truncated JSON and oversized documents" {
  let s = raw_sample()
  for n in 0..<s.length() {
    let result = Some(decode_shift(s[:n].to_owned())) catch { _ => None }
    assert_true(result is None)
  }
  let result = Some(decode_shift(" ".repeat(1048577))) catch { _ => None }
  assert_true(result is None)
}
