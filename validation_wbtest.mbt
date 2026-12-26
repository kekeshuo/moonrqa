///|
test "report capacity accounts for every line and its separators" {
  let base = recurrence_from_rows([[1]]).unwrap().quantify(2, 2).unwrap()
  for length in [1023, 1024] {
    let summary = {
      ..base,
      recurrent: length * 2,
      eligible: length * 2,
      determinism: 1.0,
      longest_diagonal: length,
      mean_diagonal: Some(length.to_double()),
      divergence: Some(1.0 / length.to_double()),
    }
    assert_eq(summary.validate() is Ok(_), length == 1023)
    assert_eq(
      thresholds_csv([{ threshold: 0.0, summary, }]) is Ok(_),
      length == 1023,
    )
  }
  let singles = {
    ..base,
    recurrent: 1048576,
    eligible: 1048576,
    laminarity: 1.0,
    longest_vertical: 1,
    trapping_time: Some(1.0),
  }
  assert_true(singles.validate() is Err(_))
}

///|
test "report geometry reserves area for diagonal and vertical spans" {
  let base = recurrence_from_rows([[1]]).unwrap().quantify(1, 1).unwrap()
  for length in [1024, 1025] {
    let summary = {
      ..base,
      recurrent: length,
      eligible: length,
      longest_diagonal: length,
      mean_diagonal: Some(length.to_double()),
      divergence: Some(1.0 / length.to_double()),
    }
    assert_eq(summary.validate() is Ok(_), length == 1024)
    assert_eq(
      thresholds_csv([{ threshold: 0.0, summary, }]) is Ok(_),
      length == 1024,
    )
  }
  for height in [2048, 2049] {
    let points = height + 511
    let summary = {
      ..base,
      recurrent: points,
      eligible: points,
      determinism: 512.0 / points.to_double(),
      longest_diagonal: 512,
      mean_diagonal: Some(512.0),
      divergence: Some(1.0 / 512.0),
      laminarity: height.to_double() / points.to_double(),
      longest_vertical: height,
      trapping_time: Some(height.to_double()),
    }
    assert_eq(summary.validate() is Ok(_), height == 2048)
  }
}

///|
test "report geometry reserves both runs bounding a return gap" {
  let short = recurrence_from_rows([[1, 0], [1, 0], [0, 0], [1, 0], [1, 0]])
    .unwrap()
    .quantify(1, 1)
    .unwrap()
  let invalid = {
    ..short,
    eligible: 4098,
    recurrence_rate: Some(4.0 / 4098.0),
    mean_return_gap: Some(4094.0),
  }
  assert_true(invalid.validate() is Err(_))
  assert_true(thresholds_csv([{ threshold: 0.0, summary: invalid, }]) is Err(_))
  for
    (first, last, minimum) in [
      (1, 1, 1),
      (1, 2, 2),
      (2, 2, 1),
      (2, 3, 2),
      (2, 3, 4),
    ] {
    let rows = Array::makei(4096, index => {
      [if index < first || index >= 4096 - last { 1 } else { 0 }]
    })
    let real = recurrence_from_rows(rows).unwrap().quantify(1, minimum).unwrap()
    assert_eq(real.validate(), Ok(()))
    assert_eq(real.mean_return_gap, Some((4096 - first - last).to_double()))
    if minimum <= last {
      let forged = {
        ..real,
        eligible: 4097,
        recurrence_rate: Some((first + last).to_double() / 4097.0),
        mean_return_gap: Some((4097 - first - last).to_double()),
      }
      assert_true(forged.validate() is Err(_))
    }
  }
}

///|
test "line entropy must agree with the integral histogram" {
  let summary = recurrence_from_rows([[1, 1, 1, 1], [1, 1, 0, 0]])
    .unwrap()
    .quantify(1, 1)
    .unwrap()
  assert_eq(summary.validate(), Ok(()))
  assert_true((summary.vertical_entropy - @math.ln(2.0)).abs() < 1.0e-12)
  let altered = { ..summary, vertical_entropy: 0.6, }
  assert_true(altered.validate() is Err(_))
  assert_true(thresholds_csv([{ threshold: 0.0, summary: altered, }]) is Err(_))
}

///|
test "histogram feasibility must reserve a longest run" {
  assert_true(!valid_lines(16, 1.0, 5, Some(4.0), 0.0))
  assert_true(valid_lines(16, 1.0, 5, Some(4.0), @math.ln(2.0)))
  assert_true(!valid_lines(16, 1.0, 5, Some(4.0), 0.6))
}

///|
test "a single black run cannot bound a return gap" {
  let single = recurrence_from_rows([[1], [1], [0]])
    .unwrap()
    .quantify(1, 1)
    .unwrap()
  let altered = { ..single, mean_return_gap: Some(1.0), }
  assert_true(altered.validate() is Err(_))
  assert_true(thresholds_csv([{ threshold: 0.0, summary: altered, }]) is Err(_))
  let split = recurrence_from_rows([[1], [0], [1]])
    .unwrap()
    .quantify(1, 1)
    .unwrap()
  assert_eq(split.mean_return_gap, Some(1.0))
  assert_eq(split.validate(), Ok(()))
}

///|
test "validate exported public records and hard matrix shape ceilings" {
  let q = recurrence_from_rows([[1, 0], [0, 1]])
    .unwrap()
    .quantify(1, 1)
    .unwrap()
  assert_eq(q.validate(), Ok(()))
  let bad = { ..q, recurrence_rate: Some(2.0), }
  assert_true(bad.validate() is Err(_))
  assert_true(windows_csv([{ start: 0, stop: 2, summary: bad, }]) is Err(_))
  assert_true(recurrence_from_rows([Array::make(4097, 0)]) is Err(_))
  assert_eq(
    best_lag([{ lag: -2147483648, recurrent: 1, eligible: 1, rate: Some(1.0), }]),
    None,
  )
  assert_eq(
    best_lag([{ lag: 0, recurrent: 1, eligible: 2, rate: Some(1.0), }]),
    None,
  )
}

///|
test "three long lines must admit the reported entropy" {
  let rows = Array::makei(65, index => {
    [if index == 10 || index == 24 { 0 } else { 1 }]
  })
  let summary = recurrence_from_rows(rows).unwrap().quantify(1, 1).unwrap()
  assert_eq(summary.validate(), Ok(()))
  let repeated = 0.6365141682948128
  let invalid = { ..summary, vertical_entropy: repeated, }
  assert_true(invalid.validate() is Err(_))
  assert_true(thresholds_csv([{ threshold: 0.0, summary: invalid, }]) is Err(_))
  for points in [64, 85] {
    assert_true(
      valid_lines(points, 1.0, 40, Some(points.to_double() / 3.0), repeated),
    )
    assert_true(
      valid_lines(
        points,
        1.0,
        40,
        Some(points.to_double() / 3.0),
        @math.ln(3.0),
      ),
    )
  }
  assert_false(valid_lines(118, 1.0, 40, Some(118.0 / 3.0), @math.ln(3.0)))
}

///|
test "four long lines must respect integer multiplicities" {
  let rows = Array::makei(68, index => {
    [if index == 5 || index == 13 || index == 27 { 0 } else { 1 }]
  })
  let summary = recurrence_from_rows(rows).unwrap().quantify(1, 1).unwrap()
  assert_eq(summary.validate(), Ok(()))
  for entropy in [0.5623351446188083, 0.6, @math.ln(2.0)] {
    let changed = { ..summary, vertical_entropy: entropy, }
    assert_true(changed.validate() is Err(_))
    assert_true(
      thresholds_csv([{ threshold: 0.0, summary: changed, }]) is Err(_),
    )
  }
  assert_true(valid_lines(64, 1.0, 40, Some(16.0), 0.5623351446188083))
  assert_true(valid_lines(100, 1.0, 40, Some(25.0), @math.ln(2.0)))
  let entropy = entropy_part(1, 21.0) + entropy_part(20, 21.0)
  assert_true(valid_lines(80, 1.0, 40, Some(80.0 / 21.0), entropy))
  assert_false(valid_lines(81, 1.0, 40, Some(81.0 / 21.0), entropy))
}

///|
test "malformed and numeric resource boundaries" {
  assert_true(trajectory([[1.0e101]]) is Err(_))
  assert_true(trajectory([[], []]) is Err(_))
  assert_true(embed([], 1, 1) is Err(_))
  assert_true(embed([1.0, 2.0], 2, 2) is Err(_))
  let t = embed([0.0, 1.0], 1, 1).unwrap()
  assert_true(recurrence(t, -1.0, Euclidean, 0, 4) is Err(_))
  assert_true(recurrence(t, 0.0, Euclidean, -1, 4) is Err(_))
  assert_true(recurrence(t, 0.0, Euclidean, 0, 3) is Err(_))
  assert_true(distances(t, t, Manhattan, 3) is Err(_))
  assert_true(t.slice(1, 2) is Err(_))
  let r = recurrence(t, 0.0, Euclidean, 0, 4).unwrap()
  assert_true(r.cell(-1, 0) is Err(_))
  assert_true(r.quantify(0, 1) is Err(_))
  assert_true(r.quantify(1, 4097) is Err(_))
  assert_eq(r.quantify(4096, 4096).unwrap().validate(), Ok(()))
}

///|
test "reports reject impossible counts, line aggregates and window spans" {
  let white = recurrence_from_rows([[0]]).unwrap().quantify(1, 1).unwrap()
  let black = recurrence_from_rows([[1]]).unwrap().quantify(1, 1).unwrap()
  for
    summary in [
      { ..white, recurrence_rate: Some(-5.0e-13), },
      { ..black, recurrence_rate: Some(1.0 + 5.0e-13), },
      {
        ..black,
        longest_diagonal: 2,
        mean_diagonal: Some(2.0),
        divergence: Some(0.5),
      },
      { ..black, longest_vertical: 2, trapping_time: Some(2.0), },
      { ..black, determinism: 0.5, },
      { ..black, laminarity: 0.0, },
      { ..white, diagonal_entropy: 1.0, },
      { ..black, vertical_entropy: 0.5, },
      { ..black, mean_return_gap: Some(1.0), },
    ] {
    assert_true(summary.validate() is Err(_))
    assert_true(thresholds_csv([{ threshold: 0.0, summary, }]) is Err(_))
    assert_true(windows_csv([{ start: 0, stop: 4, summary, }]) is Err(_))
  }
  let samples = embed([1.0, 1.0, 1.0, 1.0], 1, 1).unwrap()
  let summary = recurrence(samples, 0.0, Chebyshev, 0, 16)
    .unwrap()
    .quantify(2, 2)
    .unwrap()
  assert_true(windows_csv([{ start: 0, stop: 1, summary, }]) is Err(_))
  assert_true(windows_csv([{ start: 3, stop: 7, summary, }]) is Ok(_))
  assert_true(
    windows_csv(window_rqa(samples, 1, 1, 0.0, Euclidean, 0, 1, 1, 4).unwrap())
    is Ok(_),
  )
}

///|
test "return gap with two recurrent points is one integer run" {
  let summary = recurrence_from_rows([[1], [0], [0], [1]])
    .unwrap()
    .quantify(1, 1)
    .unwrap()
  assert_eq(summary.validate(), Ok(()))
  assert_eq(summary.mean_return_gap, Some(2.0))
  let fractional = { ..summary, mean_return_gap: Some(1.5), }
  assert_true(fractional.validate() is Err(_))
  let gaps = recurrence_from_rows([[1], [0], [1], [0], [0], [1]])
    .unwrap()
    .quantify(1, 1)
    .unwrap()
  assert_eq(gaps.mean_return_gap, Some(1.5))
  assert_eq(gaps.validate(), Ok(()))
  assert_true(!valid_gap_mean(1.25, 3, 5))
  assert_true(valid_gap_mean(1.25, 4, 5))
  assert_true(valid_gap_mean(524287.0 / 524286.0, 524286, 524287))
}

///|
test "filtering cannot discard points while keeping length-one runs" {
  let summary = recurrence_from_rows([[1, 0], [0, 1]])
    .unwrap()
    .quantify(1, 1)
    .unwrap()
  let filtered = { ..summary, laminarity: 0.5, }
  assert_true(filtered.validate() is Err(_))
}

///|
test "two diagonals of distinct lengths have equal probability" {
  let summary = recurrence_from_rows([[1, 1], [0, 1]])
    .unwrap()
    .quantify(1, 1)
    .unwrap()
  assert_eq(summary.validate(), Ok(()))
  assert_eq(summary.mean_diagonal, Some(1.5))
  let inconsistent = { ..summary, diagonal_entropy: 0.1, }
  assert_true(inconsistent.validate() is Err(_))
}

///|
test "window diagonal runs above and below the exclusion band occur in pairs" {
  let summary = recurrence_from_rows([[1, 0, 0], [0, 1, 0]])
    .unwrap()
    .quantify(1, 1)
    .unwrap()
  assert_eq(summary.validate(), Ok(()))
  assert_true(windows_csv([{ start: 0, stop: 3, summary, }]) is Err(_))
}

///|
test "line endpoints minimum filters and lag tie rules" {
  let r = recurrence_from_rows([[1, 1], [1, 1], [1, 1]]).unwrap()
  assert_eq(r.vertical_histogram(), [0, 0, 0, 2])
  assert_eq(r.diagonal_histogram(), [0, 2, 2])
  assert_eq(r.quantify(2, 3).unwrap().laminarity, 1.0)
  assert_eq(r.quantify(3, 4).unwrap().mean_diagonal, None)
  let p = [
    { lag: 1, recurrent: 1, eligible: 2, rate: Some(0.5), },
    { lag: -1, recurrent: 1, eligible: 2, rate: Some(0.5), },
  ]
  assert_eq(best_lag(p), Some(-1))
  assert_eq(
    best_lag([{ lag: 0, recurrent: 2, eligible: 4, rate: Some(0.5), }, ..p]),
    Some(0),
  )
}
