///|
test "coordinate projection decimation and detrending" {
  let t = trajectory([[1.0, 4.0], [3.0, 3.0], [5.0, 2.0], [7.0, 1.0]]).unwrap()
  assert_eq(t.select_dimensions([1, 0]).unwrap().point(0).unwrap(), [4.0, 1.0])
  assert_eq(t.decimate(2, 1).unwrap().rows(), [[3.0, 3.0], [7.0, 1.0]])
  assert_eq(t.detrend().unwrap().rows(), [
    [0.0, 0.0],
    [0.0, 0.0],
    [0.0, 0.0],
    [0.0, 0.0],
  ])
  assert_true(t.select_dimensions([2]) is Err(_))
  assert_true(t.decimate(0, 0) is Err(_))
}

///|
test "detrending a straight line cannot create standardized variation" {
  let line = Array::makei(17, index => (5 * index).to_double())
  let residual = embed(line, 1, 1).unwrap().detrend().unwrap()
  let scaled = residual.standardize().unwrap()
  assert_eq(
    recurrence(scaled, 0.25, Chebyshev, 0, 289).unwrap().counts(),
    (272, 272),
  )
  assert_eq(residual.rows(), Array::make(17, [0.0]))
  line[8] += 1.0e-12
  let perturbed = embed(line, 1, 1).unwrap().detrend().unwrap()
  assert_true(perturbed.point(8).unwrap()[0] > 9.0e-13)
}

///|
test "large exactly representable integer progressions have zero residual" {
  let samples = Array::makei(63, index => index.to_double() * 36319351833628.0)
  let residual = embed(samples, 1, 1).unwrap().detrend().unwrap()
  assert_true(residual.rows().every(row => row[0] == 0.0))
}

///|
test "detrending preserves a small observation between opposite large endpoints" {
  let samples = embed([1.0e16, 1.0, -1.0e16], 1, 1).unwrap()
  let residual = samples.detrend().unwrap().rows()
  assert_true((residual[0][0] + 1.0 / 3.0).abs() < 1.0e-12)
  assert_true((residual[1][0] - 2.0 / 3.0).abs() < 1.0e-12)
  assert_true((residual[2][0] + 1.0 / 3.0).abs() < 1.0e-12)
}

///|
test "zero fitted trend preserves mixed scales in either direction" {
  for (large, small) in [(1.0e17, 1.0), (1.0, 1.0e-17)] {
    let values = [large, -2.0 * large, large, small, -2.0 * small, small]
    for order in [values, Array::makei(6, index => values[5 - index])] {
      let original = embed(order, 1, 1).unwrap()
      let residual = original.detrend().unwrap()
      assert_eq(residual.rows(), original.rows())
      assert_eq(
        recurrence(residual, small * 0.25, Chebyshev, 0, 36).unwrap().counts(),
        (4, 30),
      )
    }
  }
  let flat = embed([1.0, -2.0, 1.0, 0.0, 0.0, 0.0], 1, 1).unwrap()
  assert_eq(flat.detrend().unwrap(), flat)
}

///|
test "nonzero fitted trend retains small residuals after cancellation" {
  let source = embed([1.0e17, -2.0e17, 1.0e17, 1.0, 2.0, 3.0], 1, 1).unwrap()
  let residual = source.detrend().unwrap()
  assert_eq(residual.slice(3, 3).unwrap().rows(), [
    [-11.0 / 35.0],
    [2.0 / 35.0],
    [3.0 / 7.0],
  ])
}
