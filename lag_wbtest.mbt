///|
test "cross lag sign and unsupported lags" {
  let a = embed([0.0, 1.0, 2.0], 1, 1).unwrap()
  let b = embed([9.0, 0.0, 1.0, 2.0], 1, 1).unwrap()
  let r = cross_recurrence(a, b, 0.0, Chebyshev, 12).unwrap()
  let p = r.lag_profile(-4, 4).unwrap()
  assert_eq(best_lag(p), Some(1))
  assert_eq(p[8].rate, None)
  assert_eq(best_lag([]), None)
}

///|
test "lag comparisons use exact counts after rate validation" {
  let supported : LagPoint = {
    lag: 0,
    recurrent: 6,
    eligible: 20,
    rate: Some(0.3),
  }
  let rounded : LagPoint = {
    lag: 1,
    recurrent: 3,
    eligible: 10,
    rate: Some(0.1 + 0.2),
  }
  assert_eq(best_lag([supported, rounded]), Some(0))
  assert_eq(best_lag([rounded, supported]), Some(0))
  assert_eq(
    best_lag([{ ..rounded, recurrent: 0, rate: Some(-1.0e-13), }]),
    None,
  )
  assert_eq(
    best_lag([{ ..rounded, recurrent: 10, rate: Some(1.0 + 1.0e-13), }]),
    None,
  )
}
