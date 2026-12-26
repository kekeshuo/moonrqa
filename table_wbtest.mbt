///|
test "report capacity respects both triangles of partial windows" {
  let singles = recurrence_from_rows([[1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 0]])
    .unwrap()
    .quantify(2, 1)
    .unwrap()
  assert_eq(singles.validate(), Ok(()))
  assert_true(windows_csv([{ start: 0, stop: 4, summary: singles, }]) is Err(_))
  let base = recurrence_from_rows([[1]]).unwrap().quantify(2, 2).unwrap()
  let crowded = {
    ..base,
    recurrent: 18,
    eligible: 20,
    recurrence_rate: Some(0.9),
    determinism: 16.0 / 18.0,
    longest_diagonal: 4,
    mean_diagonal: Some(4.0),
    divergence: Some(0.25),
  }
  assert_eq(crowded.validate(), Ok(()))
  assert_true(windows_csv([{ start: 0, stop: 5, summary: crowded, }]) is Err(_))
  let edge = recurrence_from_rows([
      [-1, 1, 0, 1],
      [1, -1, 1, 0],
      [0, 1, -1, 1],
      [1, 0, 1, -1],
    ])
    .unwrap()
    .quantify(2, 1)
    .unwrap()
  assert_true(windows_csv([{ start: 0, stop: 4, summary: edge, }]) is Ok(_))
}

///|
test "report geometry of a full window includes every eligible line" {
  let flat = recurrence_from_rows([[1, 1, 1, 1, 1, 1]])
    .unwrap()
    .quantify(1, 1)
    .unwrap()
  assert_eq(flat.validate(), Ok(()))
  assert_true(windows_csv([{ start: 0, stop: 3, summary: flat, }]) is Err(_))
  let source = embed(Array::make(12, 0.0), 1, 1).unwrap()
  for width in [0, 1, 5, 10, 11] {
    for minimum in 1..<=12 {
      let real = window_rqa(
        source,
        12,
        1,
        0.0,
        Chebyshev,
        width,
        minimum,
        13 - minimum,
        144,
      ).unwrap()
      assert_true(windows_csv(real) is Ok(_))
    }
  }
  let real = window_rqa(source, 3, 1, 0.0, Chebyshev, 0, 1, 1, 144).unwrap()[0]
  let wrong = {
    ..real.summary,
    longest_vertical: 1,
    trapping_time: Some(1.0),
    vertical_entropy: 0.0,
  }
  assert_true(windows_csv([{ ..real, summary: wrong, }]) is Err(_))
}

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
