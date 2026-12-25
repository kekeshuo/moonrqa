///|
test "three norms and preallocation budget" {
  let t = trajectory([[0.0, 0.0], [3.0, 4.0]]).unwrap()
  assert_eq(distance(t, 0, t, 1, Euclidean).unwrap(), 5.0)
  assert_eq(distance(t, 0, t, 1, Manhattan).unwrap(), 7.0)
  assert_eq(distance(t, 0, t, 1, Chebyshev).unwrap(), 4.0)
  assert_true(distances(t, t, Euclidean, 3) is Err(_))
  assert_eq(distances(t, t, Euclidean, 4).unwrap()[1][0], 5.0)
}

///|
test "equal Euclidean distances survive every coordinate permutation" {
  let source = trajectory([[0.0, 0.0, 0.0], [5.0, 2.0, 2.0], [-2.0, -5.0, -2.0]]).unwrap()
  for axes in [[0, 1, 2], [0, 2, 1], [1, 0, 2], [1, 2, 0], [2, 0, 1], [2, 1, 0]] {
    let ordered = source.select_dimensions(axes).unwrap()
    let chosen = recurrence_at_rate(ordered, 0.3, Euclidean, 0, 9).unwrap()
    assert_eq(chosen.threshold, 33.0.sqrt())
    assert_eq(chosen.matrix.counts(), (4, 6))
  }
  let triangle = trajectory([[0.0, 0.0], [20.0, 99.0], [0.0, -101.0]]).unwrap()
  let selected = recurrence_at_rate(triangle, 0.3, Euclidean, 0, 9).unwrap()
  assert_eq(selected.threshold, 101.0)
  assert_eq(selected.matrix.counts(), (4, 6))
  let close = embed([0.0, 1.0, -1.0000000000000002], 1, 1).unwrap()
  assert_eq(
    recurrence_at_rate(close, 0.3, Euclidean, 0, 9).unwrap().matrix.counts(),
    (2, 6),
  )
}

///|
test "distance keeps subnormals and small contributions to a large sum" {
  let samples = trajectory([
    [0.0, 0.0, 0.0],
    [1.0e16, 1.0, 1.0],
    [0.0, 5.0e-324, 0.0],
  ]).unwrap()
  assert_eq(distance(samples, 0, samples, 2, Euclidean).unwrap(), 5.0e-324)
  assert_eq(
    distance(samples, 0, samples, 1, Manhattan).unwrap(),
    10000000000000002.0,
  )
}

///|
test "distance rounding at the halfway point is independent of axis order" {
  let delta = [
    3.3306690738754696e-16, 5.960464477539063e-8, 5.551115123125783e-16, 6.0,
  ]
  let samples = trajectory([Array::make(4, 0.0), delta]).unwrap()
  let reverse = samples.select_dimensions([3, 2, 1, 0]).unwrap()
  assert_eq(
    distance(samples, 0, samples, 1, Euclidean),
    distance(reverse, 0, reverse, 1, Euclidean),
  )
}
