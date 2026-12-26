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
test "CSV rejects bare carriage returns before trimming records or fields" {
  let mixed = trajectory_csv("x\r\n1\n1\r\n2\n", true).unwrap()
  assert_eq(mixed.rows(), [[1.0], [1.0], [2.0]])
  assert_true(trajectory_csv("x\r1\n1\n2", true) is Err(_))
  for text in ["1\r\r\n2", "1\r,2", "1,\r2", "1\r", "\r1", "1\n2\r"] {
    assert_true(trajectory_csv(text, false) is Err(_))
  }
}

///|
test "CSV separators preserve long zero-padded numbers only between digits" {
  for
    token in [
      "0_1", "0_00000000000000000001", "0_000_000_000_000_000_000_001", "+0_00000000000000000001",
      "0_00000000000000000001.0", "0_00000000000000000001e0",
    ] {
    assert_eq(trajectory_csv(token, false).unwrap().rows(), [[1.0]])
  }
  let values = trajectory_csv(
    "-0_00000000000000000001,0_00000000000000000000,1_2.3_4e-0_1", false,
  )
  assert_eq(values.unwrap().rows(), [[-1.0, 0.0, 1.234]])
  for
    token in [
      "_1", "1_", "0__1", "1_.0", "1._0", "1_e2", "1e_1", "1e+_2", "1e1_", "-_1",
    ] {
    assert_true(
      trajectory_csv(token, false) is Err(Invalid("CSV number at line 1")),
    )
  }
  assert_true(trajectory_json("[[1_0]]") is Err(_))
}

///|
test "CSV large exponents cannot hide an out-of-range coordinate" {
  let zeros = String::make(65535, '0')
  let decimal = "0.\{zeros}1"
  assert_eq(trajectory_csv("\{decimal}e65536", false).unwrap().rows(), [[1.0]])
  assert_true(trajectory_csv("\{decimal}e655360", false) is Err(_))
  assert_true(trajectory_csv("\{decimal}e+65536x", false) is Err(_))
  let signed = trajectory_csv("-\{decimal}25E+65_536", false).unwrap()
  assert_eq(signed.rows(), [[-1.25]])
}

///|
test "bounded splitting keeps the full header and rejects extra rows or fields" {
  let rows = Array::make(4096, "1\r\n").join("")
  assert_eq(trajectory_csv("x\n\{rows}", true).unwrap().len(), 4096)
  assert_true(trajectory_csv("x\n\{rows}1\n", true) is Err(_))
  let excess = "\{rows}1\r\n1\r\n1\r\n"
  assert_true(trajectory_csv(excess, false) is Err(Limit("CSV data rows")))
  assert_true(trajectory_csv("\{rows}\n1", false) is Err(_))
  let wide = Array::make(65, "1").join(",")
  assert_true(trajectory_csv(wide, false) is Err(_))
  assert_true(trajectory_csv("\{wide}\n\{wide}", true) is Err(_))
  assert_true(trajectory_json("[[\{wide}]]") is Err(_))
  let tall = Array::make(4097, "[1]").join(",")
  assert_true(trajectory_json("[\{tall}]") is Err(_))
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
