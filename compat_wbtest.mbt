///|
test "json depth limit respects quoted brackets and escaped quotes" {
  check_document_depth("[{\"text\":\"\\\"[[[[[[[[[[[[[[[[[[[\"}]")
  let text = "[".repeat(17) + "0" + "]".repeat(17)
  let rejected = Some(check_document_depth(text)) catch { _ => None }
  assert_true(rejected is None)
}

///|
test "type errors identify the nested field from the input" {
  let raw =
    #|{"schema":1,"slots":3,"blocked":[],"feeders":[{"id":"F","width":1,"starts":[],"load":1,"unload":1,"locked":"yes"}],"initial":[0],"jobs":[{"id":"a","need":["F"]}]}
  let error = try {
    ignore(decode_shift(raw))
    ""
  } catch {
    Invalid(message) => message
  }
  assert_true(error.contains("locked"))
}
