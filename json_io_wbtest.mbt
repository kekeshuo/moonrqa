///|
test "JSON roundtrip null undefined values and report schema" {
  let t = trajectory_json("[[0,1],[2,3]]").unwrap()
  assert_eq(trajectory_json(t.to_json().stringify()).unwrap(), t)
  let report = analysis_json(t, 1.0, Euclidean, 0, 2, 2, 4).unwrap().stringify()
  assert_true(report.contains("moonrqa/1"))
  assert_true(report.contains("mean_diagonal"))
  let empty = recurrence_from_rows([[-1]])
    .unwrap()
    .quantify(2, 2)
    .unwrap()
    .to_json()
    .stringify()
  assert_true(empty.contains("null"))
  for s in ["{}", "[[null]]", "[[1],[2,3]]", "[[1e200]]", "[[[1]]]"] {
    assert_true(trajectory_json(s) is Err(_))
  }
}

///|
test "trajectory JSON distinguishes depth, syntax and row shape" {
  for text in ["[[[[0]]]]", "[[\"\\\"[[[{{\"]]", "{\"a\":[[{}]]}"] {
    assert_true(
      trajectory_json(text)
      is Err(Invalid("trajectory JSON must be numeric rows")),
    )
  }
  for
    text in [
      "[[[[[0]]]]]", "{\"a\":[[[{}]]]}", "[\"\\\\\",[[[[0]]]]]", "{\"a\":1,\"a\":2}",
      "[[0]",
    ] {
    assert_true(
      trajectory_json(text) is Err(Invalid("trajectory JSON syntax/depth")),
    )
  }
  assert_eq(trajectory_json("[[-2.5e1],[0]]").unwrap().rows(), [[-25.0], [0.0]])
}

///|
test "JSON combines large exponents and decimal positions before rounding" {
  let zeros = String::make(100000, '0')
  let decimal = "0.\{zeros}1"
  let text = "[[1,\{decimal}e100001],[-\{decimal}25E+100001,2]]"
  assert_eq(trajectory_json(text).unwrap().rows(), [[1.0, 1.0], [-1.25, 2.0]])
  assert_eq(trajectory_json("[[\{decimal}e100101]]").unwrap().rows(), [
    [1.0e100],
  ])
  assert_true(trajectory_json("[[\{decimal}e100102]]") is Err(_))
  assert_eq(trajectory_json("[[1\{zeros}0e-100001]]").unwrap().rows(), [[1.0]])
  assert_true(trajectory_json("[[\"\{decimal}e100001\"]]") is Err(_))
  let tiny = trajectory_json("[[0.\{zeros}5e99677,1e-9\{zeros}]]").unwrap()
  assert_eq(tiny.rows(), [[5.0e-324, 0.0]])
  assert_true(trajectory_json("[[1e9\{zeros}]]") is Err(_))
  assert_true(trajectory_json("[[\{decimal}e+]]") is Err(_))
}

///|
test "summary optionals serialize as scalar or null rather than tagged arrays" {
  let q = recurrence_from_rows([[1]]).unwrap().quantify(1, 1).unwrap()
  let json = q.to_json()
  guard json is Json::Object(fields) else { abort("summary object") }
  assert_eq(fields.get("recurrence_rate"), Some(Json::number(1.0)))
  assert_eq(fields.get("mean_diagonal"), Some(Json::number(1.0)))
}
