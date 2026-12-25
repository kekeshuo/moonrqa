///|
test "embedding delay slicing and population scaling" {
  let t = embed([0.0, 1.0, 2.0, 3.0, 4.0], 2, 2).unwrap()
  assert_eq(t.rows(), [[0.0, 2.0], [1.0, 3.0], [2.0, 4.0]])
  assert_eq(t.slice(1, 1).unwrap().rows(), [[1.0, 3.0]])
  assert_true(t.slice(2, 2) is Err(_))
  assert_true(embed([1.0], 2, 1) is Err(_))
  let s = trajectory([[2.0], [2.0]]).unwrap().standardize().unwrap()
  assert_eq(s.rows(), [[0.0], [0.0]])
  assert_eq(t.standardize().unwrap().point(1).unwrap(), [0.0, 0.0])
}

///|
test "scaling preserves small residuals between opposite outliers" {
  for
    values in [
      [-1.0e16, -1.0, 0.0, 1.0, 1.0e16],
      [1.0, -1.0e-17, 0.0, 1.0e-17, -1.0],
    ] {
    let source = embed(values, 1, 1).unwrap()
    let scaled = source.standardize().unwrap()
    assert_eq(scaled.point(2).unwrap(), [0.0])
    assert_eq(
      recurrence(scaled, 1.0e-20, Chebyshev, 0, 25).unwrap().counts(),
      (0, 20),
    )
    let inner = scaled.slice(1, 3).unwrap().standardize().unwrap()
    assert_eq(
      recurrence(inner, 0.25, Chebyshev, 0, 9).unwrap().counts(),
      (0, 6),
    )
  }
}

///|
test "scaling preserves representable subnormal scores" {
  let source = embed([-1.0e100, -2.0e-224, 0.0, 2.0e-224, 1.0e100], 1, 1).unwrap()
  let scaled = source.standardize().unwrap()
  assert_eq(scaled.point(1).unwrap(), [-5.0e-324])
  assert_eq(scaled.point(2).unwrap(), [0.0])
  assert_eq(scaled.point(3).unwrap(), [5.0e-324])
}

///|
test "scaling close large coordinates is independent of row order" {
  let values = [1.0e16, 1.0e16 + 2.0, 1.0e16 + 4.0]
  let original = embed(values, 1, 1).unwrap().standardize().unwrap()
  let shifted = embed([values[1], values[2], values[0]], 1, 1)
    .unwrap()
    .standardize()
    .unwrap()
  assert_eq(original.point(1).unwrap(), [0.0])
  assert_eq(shifted.point(0).unwrap(), [0.0])
  assert_eq(original.point(0).unwrap(), shifted.point(2).unwrap())
  assert_eq(original.point(2).unwrap(), shifted.point(1).unwrap())
  assert_true(original.point(2).unwrap()[0] > 1.2)
}
