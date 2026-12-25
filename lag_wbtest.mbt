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
test "lag support must fit both matrix side and area limits" {
  let fallback : LagPoint = {
    lag: 0,
    recurrent: 3,
    eligible: 4,
    rate: Some(0.75),
  }
  for
    (lag, support) in [
      (4096, 1),
      (-4096, 1),
      (4095, 2),
      (0, 1025),
      (1, 1024),
      (-1, 1024),
    ] {
    let invalid : LagPoint = {
      lag,
      recurrent: support,
      eligible: support,
      rate: Some(1.0),
    }
    assert_eq(best_lag([invalid, fallback]), Some(0))
    assert_true(lags_csv([invalid]) is Err(_))
  }
  for
    (lag, support) in [
      (4095, 1),
      (-4095, 1),
      (0, 1024),
      (-1, 1023),
      (3840, 256),
    ] {
    let valid : LagPoint = {
      lag,
      recurrent: support,
      eligible: support,
      rate: Some(1.0),
    }
    assert_eq(best_lag([valid]), Some(lag))
    assert_true(lags_csv([valid]) is Ok(_))
  }
  let real = recurrence_from_rows([Array::make(4096, 1)])
    .unwrap()
    .lag_profile(4095, 4096)
    .unwrap()
  assert_true(lags_csv(real) is Ok(_))
  assert_eq(best_lag(real), Some(4095))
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
