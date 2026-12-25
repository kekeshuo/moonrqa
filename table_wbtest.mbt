///|
test "a single mirrored pair cannot bound a window return gap" {
  let source = embed([0.0, 1.0, 2.0, 0.0], 1, 1).unwrap()
  let window = window_rqa(source, 4, 1, 0.0, Chebyshev, 0, 1, 1, 16).unwrap()[0]
  assert_true(windows_csv([window]) is Ok(_))
  let altered = { ..window.summary, mean_return_gap: Some(1.0), }
  assert_true(windows_csv([{ ..window, summary: altered, }]) is Err(_))
}

///|
test "numeric tables retain undefined cells and recompute lag fractions" {
  let t = embed([0.0, 1.0], 1, 1).unwrap()
  let w = window_rqa(t, 2, 1, 0.0, Chebyshev, 0, 2, 2, 4).unwrap()
  let text = windows_csv(w).unwrap()
  assert_true(text.has_prefix("start,stop,recurrent,eligible"))
  assert_true(text.contains("0,2,0,2,0"))
  let s = threshold_scan(t, [0.0, 1.0], Chebyshev, 0, 2, 2, 8).unwrap()
  assert_true(thresholds_csv(s).unwrap().has_prefix("threshold,"))
  assert_eq(
    lags_csv([{ lag: 0, recurrent: 1, eligible: 2, rate: Some(9.0), }]).unwrap(),
    "lag,recurrent,eligible,rate\n0,1,2,0.5\n",
  )
  assert_true(
    lags_csv([{ lag: 0, recurrent: 3, eligible: 2, rate: None, }]) is Err(_),
  )
}
