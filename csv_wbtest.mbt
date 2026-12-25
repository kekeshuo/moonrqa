///|
test "CSV numeric dialect roundtrip CRLF headers and malformed input" {
  let t = trajectory_csv("a,b\r\n1,2\r\n3,4\r\n", true).unwrap()
  assert_eq(t.rows(), [[1.0, 2.0], [3.0, 4.0]])
  assert_eq(trajectory_csv(t.to_csv(), false).unwrap(), t)
  for text in ["1,,2", "1,2\n3", "1\n\n2", "NaN", "1,\"2\""] {
    assert_true(trajectory_csv(text, false) is Err(_))
  }
  assert_true(trajectory_csv("a,b\n1", true) is Err(_))
}

///|
test "compact powers of ten fit the text budget even at full shape" {
  let source = trajectory(Array::make(4096, Array::make(64, 1.0e10))).unwrap()
  let csv = source.to_csv()
  assert_true(csv.length() <= 2097152)
  assert_true(trajectory_csv(csv, false).unwrap() == source)
  let json = source.to_json().stringify()
  assert_true(json.length() <= 2097152)
  assert_true(trajectory_json(json).unwrap() == source)
}

///|
test "compact small powers and numeric boundaries preserve their values" {
  let samples = trajectory([
    [1.0e-6, -1.0e-5, -2.0e10, 1.0e100, 5.0e-324, 0.0, 1.00001],
  ]).unwrap()
  assert_true(samples.to_csv().has_prefix("1e-6,-1e-5,-2e10,"))
  assert_eq(trajectory_csv(samples.to_csv(), false).unwrap(), samples)
  assert_eq(trajectory_json(samples.to_json().stringify()).unwrap(), samples)
}
