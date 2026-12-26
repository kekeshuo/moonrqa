///|
fn csv_option(value : Double?) -> String {
  match value {
    None => ""
    Some(x) => x.to_string()
  }
}

///|
fn summary_columns(q : RqaSummary) -> String {
  "\{q.recurrent},\{q.eligible},\{csv_option(q.recurrence_rate)},\{q.determinism},\{q.laminarity},\{csv_option(q.mean_diagonal)},\{q.longest_diagonal},\{csv_option(q.divergence)},\{q.diagonal_entropy},\{csv_option(q.trapping_time)},\{q.longest_vertical},\{q.vertical_entropy},\{csv_option(q.mean_return_gap)}"
}

///|
fn summary_header() -> String {
  "recurrent,eligible,recurrence_rate,determinism,laminarity,mean_diagonal,longest_diagonal,divergence,diagonal_entropy,trapping_time,longest_vertical,vertical_entropy,mean_return_gap"
}

///|
fn full_window_lines(
  side : Int32,
  fraction : Double,
  longest : Int32,
  mean : Double?,
  entropy : Double,
) -> Bool {
  guard mean is Some(average) else { return longest == 0 }
  let shortest = @math.round(2.0 * average).to_int() - side
  if longest != side || shortest < 1 || shortest > side {
    return false
  }
  let lengths = side - shortest + 1
  let points = lengths * (side + shortest)
  (fraction - points.to_double() / (side * (side + 1)).to_double()).abs() <=
  1.0e-12 &&
  (average - (side + shortest).to_double() / 2.0).abs() <= 1.0e-12 &&
  (entropy - @math.ln(lengths.to_double())).abs() <= 1.0e-12
}

///|
/// Numeric-only tables do not accept user-controlled formulas or field labels.
pub fn windows_csv(windows : Array[WindowSummary]) -> Result[String, RqaError] {
  if windows.length() > 4096 {
    return Err(Limit("window report rows"))
  }
  let out = StringBuilder()
  out.write_string("start,stop,\{summary_header()}\n")
  for window in windows {
    match window.summary.validate() {
      Err(e) => return Err(e)
      Ok(_) => ()
    }
    if window.start < 0 || window.stop <= window.start || window.stop > 4096 {
      return Err(Invalid("window report positions"))
    }
    let size = window.stop - window.start
    let summary = window.summary
    let side = summary.eligible.to_double().sqrt().to_int()
    if size > 1024 ||
      side >= size ||
      side * (side + 1) != summary.eligible ||
      summary.recurrent % 2 != 0 ||
      !valid_lines(
        summary.recurrent / 2,
        summary.determinism,
        summary.longest_diagonal,
        summary.mean_diagonal,
        summary.diagonal_entropy,
      ) ||
      summary.longest_diagonal > side ||
      summary.longest_vertical > side {
      return Err(Invalid("window report geometry"))
    }
    let tracks : LineTracks = { ramp: side, length: 0, copies: 0, }
    if !summary.fits_tracks(tracks, tracks) ||
      summary.max_diagonal_runs() < 2 * summary.longest_vertical {
      return Err(Invalid("window report line capacity"))
    }
    if summary.recurrent == summary.eligible &&
      (
        !full_window_lines(
          side,
          summary.determinism,
          summary.longest_diagonal,
          summary.mean_diagonal,
          summary.diagonal_entropy,
        ) ||
        !full_window_lines(
          side,
          summary.laminarity,
          summary.longest_vertical,
          summary.trapping_time,
          summary.vertical_entropy,
        )
      ) {
      return Err(Invalid("full window line aggregates"))
    }
    let diagonal = if summary.recurrent == 0 {
      0
    } else {
      summary.longest_diagonal.max(1)
    }
    let segments = diagonal + diagonal.max(summary.longest_vertical)
    let max_gaps = summary.max_vertical_runs() - segments
    if max_gaps < 0 || summary.longest_vertical > summary.recurrent / 2 {
      return Err(Invalid("window report line geometry"))
    }
    if summary.mean_return_gap is Some(gap) &&
      (
        gap > (side - summary.min_gap_anchors()).to_double() ||
        !valid_gap_mean(gap, max_gaps, summary.eligible - summary.recurrent)
      ) {
      return Err(Invalid("window report return gap"))
    }
    out.write_string(
      "\{window.start},\{window.stop},\{summary_columns(window.summary)}\n",
    )
  }
  Ok(out.to_string())
}

///|
pub fn thresholds_csv(
  scan : Array[ThresholdSummary],
) -> Result[String, RqaError] {
  if scan.length() > 256 {
    return Err(Limit("threshold report rows"))
  }
  let out = StringBuilder()
  out.write_string("threshold,\{summary_header()}\n")
  for row in scan {
    match row.summary.validate() {
      Err(e) => return Err(e)
      Ok(_) => ()
    }
    if !finite(row.threshold) || row.threshold < 0.0 {
      return Err(Invalid("threshold report value"))
    }
    out.write_string("\{row.threshold},\{summary_columns(row.summary)}\n")
  }
  Ok(out.to_string())
}

///|
pub fn lags_csv(profile : Array[LagPoint]) -> Result[String, RqaError] {
  if profile.length() > 8193 {
    return Err(Limit("lag report rows"))
  }
  let out = StringBuilder()
  out.write_string("lag,recurrent,eligible,rate\n")
  for row in profile {
    if !row.valid_counts() {
      return Err(Invalid("lag report counts"))
    }
    // Recompute ratio to avoid trusting externally constructed summary fields.
    let rate = if row.eligible == 0 {
      None
    } else {
      Some(row.recurrent.to_double() / row.eligible.to_double())
    }
    out.write_string(
      "\{row.lag},\{row.recurrent},\{row.eligible},\{csv_option(rate)}\n",
    )
  }
  Ok(out.to_string())
}
