///|
fn entropy_part(count : Int32, lines : Double) -> Double {
  if count == 0 {
    return 0.0
  }
  let probability = count.to_double() / lines
  -probability * @math.ln(probability)
}

///|
fn matches_histogram(
  counts : Array[Int32],
  longest_bin : Int32,
  remaining : Int32,
  largest : Int32,
  lines : Double,
  entropy : Double,
) -> Bool {
  if remaining == 0 {
    counts[longest_bin] += 1
    let mut expected = 0.0
    for count in counts {
      expected += entropy_part(count, lines)
    }
    counts[longest_bin] -= 1
    return (entropy - expected).abs() <= 1.0e-12
  }
  if counts[0] == 0 {
    return false
  }
  counts[0] -= 1
  for offset in 1..<=largest.min(remaining) {
    counts[offset] += 1
    if matches_histogram(
        counts,
        longest_bin,
        remaining - offset,
        offset,
        lines,
        entropy,
      ) {
      return true
    }
    counts[offset] -= 1
  }
  counts[0] += 1
  false
}

///|
fn possible_counts(
  counts : Array[Int32],
  span : Int32,
  deficit : Int32,
) -> Bool {
  let last = counts.length() - 1
  if last == 1 {
    return counts.any(count => deficit % count == 0 && deficit / count <= span)
  }
  let mut smallest = 0
  let mut largest = 0
  let mut divisor = 0
  for index, count in counts {
    smallest += index * count
    if index < last {
      largest += (span - index) * count
    }
    let mut rest = count
    while rest != 0 {
      let next = divisor % rest
      divisor = rest
      rest = next
    }
  }
  deficit >= smallest && deficit <= largest && deficit % divisor == 0
}

///|
fn matches_frequencies(
  counts : Array[Int32],
  remaining : Int32,
  span : Int32,
  deficit : Int32,
  lines : Double,
  entropy : Double,
) -> Bool {
  if remaining == 0 {
    return entropy.abs() <= 1.0e-12 && possible_counts(counts, span, deficit)
  }
  if counts.length() > span || entropy < -1.0e-12 {
    return false
  }
  let limit = if counts.is_empty() {
    remaining - 1
  } else {
    counts[counts.length() - 1].min(remaining)
  }
  for count in 1..<=limit {
    counts.push(count)
    let found = matches_frequencies(
      counts,
      remaining - count,
      span,
      deficit,
      lines,
      entropy - entropy_part(count, lines),
    )
    ignore(counts.pop())
    if found {
      return true
    }
  }
  false
}

///|
fn valid_lines(
  recurrent : Int32,
  fraction : Double,
  longest : Int32,
  mean : Double?,
  entropy : Double,
) -> Bool {
  if longest == 0 {
    return fraction == 0.0 && mean == None && entropy == 0.0
  }
  guard mean is Some(average) else { return false }
  if longest < 1 ||
    longest > recurrent ||
    longest > 4096 ||
    !finite(fraction) ||
    fraction <= 0.0 ||
    fraction > 1.0 ||
    !finite(average) ||
    average < 1.0 ||
    average > longest.to_double() ||
    !finite(entropy) ||
    entropy < 0.0 {
    return false
  }
  let points = @math.round(fraction * recurrent.to_double())
  let lines = @math.round(points / average)
  let minimum = if points < recurrent.to_double() { 2.0 } else { 1.0 }
  if lines < 1.0 ||
    longest.to_double() < minimum ||
    points < longest.to_double() + minimum * (lines - 1.0) ||
    points > lines * longest.to_double() ||
    (fraction - points / recurrent.to_double()).abs() > 1.0e-12 ||
    (average - points / lines).abs() > 1.0e-12 {
    return false
  }
  if points == lines * longest.to_double() {
    return entropy == 0.0
  }
  let span = longest - minimum.to_int()
  let excess = points - longest.to_double() - minimum * (lines - 1.0)
  let deficit = lines * longest.to_double() - points
  if span == 1 {
    let short = deficit.to_int()
    let expected = entropy_part(short, lines) +
      entropy_part(lines.to_int() - short, lines)
    return (entropy - expected).abs() <= 1.0e-12
  }
  let budget = excess.min(deficit)
  if budget <= 16.0 {
    let limit = budget.to_int().min(span)
    let longest_bin = if deficit <= excess { 0 } else { span.min(limit + 1) }
    let counts = Array::make(limit.max(longest_bin) + 1, 0)
    counts[0] = lines.to_int() - 1
    return matches_histogram(
      counts,
      longest_bin,
      budget.to_int(),
      limit,
      lines,
      entropy,
    )
  }
  if lines <= 16.0 {
    return matches_frequencies(
      [],
      lines.to_int(),
      span,
      deficit.to_int(),
      lines,
      entropy,
    )
  }
  let least_entropy = entropy_part(1, lines) +
    entropy_part(lines.to_int() - 1, lines)
  if (entropy - least_entropy).abs() <= 1.0e-12 {
    return deficit <= span.to_double() ||
      excess.to_int() % (lines.to_int() - 1) == 0
  }
  let next_entropy = entropy_part(2, lines) +
    entropy_part(lines.to_int() - 2, lines)
  let categories = lines.min(span.to_double() + 1.0)
  entropy + 1.0e-12 >= next_entropy && entropy <= @math.ln(categories) + 1.0e-12
}

///|
priv struct LineTracks {
  ramp : Int32
  length : Int32
  copies : Int32
}

///|
fn LineTracks::excess(self : LineTracks, longest : Int32, cut : Int32) -> Int32 {
  let span = longest + 1
  let value = longest - cut
  let flat = (self.length + 1) / span * value +
    ((self.length + 1) % span - 1 - cut).max(0)
  let blocks = (self.ramp + 1) / span
  let tail = (self.ramp + 1) % span
  let full = blocks * (blocks - 1) / 2 * span + blocks * (tail + 1)
  let leftover = (tail - 1 - cut).max(0)
  self.copies * flat +
  2 * full * value +
  blocks * (value - 1) * value +
  leftover * (leftover + 1)
}

///|
fn LineTracks::fits(
  self : LineTracks,
  recurrent : Int32,
  fraction : Double,
  longest : Int32,
  mean : Double?,
) -> Bool {
  guard mean is Some(average) else { return recurrent <= self.excess(4095, 0) }
  if recurrent > self.excess(longest, 0) {
    return false
  }
  let points = @math.round(fraction * recurrent.to_double()).to_int()
  let lines = @math.round(points.to_double() / average).to_int()
  let omitted = recurrent - points
  let shortest_limit = if lines == 1 {
    longest
  } else {
    (points - longest) / (lines - 1)
  }
  let extra = if omitted == 0 {
    0
  } else {
    (omitted - 1) / (shortest_limit - 1) + 1
  }
  let space = self.ramp * (self.ramp + 3) + self.copies * (self.length + 1)
  if recurrent + lines + extra > space {
    return false
  }
  let mut low = 0
  let mut high = (points - 1) / lines
  while low < high {
    let cut = (low + high) / 2
    if self.excess(longest, cut) <= self.excess(longest, cut + 1) + lines {
      high = cut
    } else {
      low = cut + 1
    }
  }
  points <= self.excess(longest, low) + low * lines
}

///|
fn RqaSummary::fits_tracks(
  self : RqaSummary,
  diagonal : LineTracks,
  vertical : LineTracks,
) -> Bool {
  diagonal.fits(
    self.recurrent,
    self.determinism,
    self.longest_diagonal,
    self.mean_diagonal,
  ) &&
  vertical.fits(
    self.recurrent,
    self.laminarity,
    self.longest_vertical,
    self.trapping_time,
  )
}

///|
fn RqaSummary::fits_rectangle(
  self : RqaSummary,
  width : Int32,
  height : Int32,
) -> Bool {
  let shorter = width.min(height)
  width * height >= self.eligible &&
  self.fits_tracks(
    { ramp: shorter - 1, length: shorter, copies: (width - height).abs() + 1, },
    { ramp: 0, length: height, copies: width, },
  )
}

///|
fn RqaSummary::fits_matrix(self : RqaSummary, min_height : Int32) -> Bool {
  if min_height <= 1024 && self.fits_rectangle(1024, 1024) {
    return true
  }
  let first = self.longest_diagonal.max((self.eligible + 4095) / 4096).max(1)
  let last = (1048576 / min_height.max(1)).min(4096)
  for width in first..<=last {
    if self.fits_rectangle(width, (1048576 / width).min(4096)) {
      return true
    }
  }
  false
}

///|
fn RqaSummary::max_diagonal_runs(self : RqaSummary) -> Int32 {
  guard self.mean_diagonal is Some(average) else { return self.recurrent }
  let points = @math.round(self.determinism * self.recurrent.to_double())
  self.recurrent - points.to_int() + @math.round(points / average).to_int()
}

///|
fn RqaSummary::max_vertical_runs(self : RqaSummary) -> Int32 {
  guard self.trapping_time is Some(average) else { return self.recurrent }
  let points = @math.round(self.laminarity * self.recurrent.to_double())
  self.recurrent - points.to_int() + @math.round(points / average).to_int()
}

///|
fn RqaSummary::min_gap_anchors(self : RqaSummary) -> Int32 {
  guard self.trapping_time is Some(average) else { return 2 }
  let points = @math.round(self.laminarity * self.recurrent.to_double())
  let omitted = self.recurrent - points.to_int()
  if omitted >= 2 {
    return 2
  }
  let required = 2 - omitted
  let other_lines = @math.round(points / average) - required.to_double()
  let remaining = points - other_lines * self.longest_vertical.to_double()
  let minimum = if omitted == 0 { 1 } else { 2 }
  omitted + remaining.max((required * minimum).to_double()).to_int()
}

///|
fn valid_gap_mean(gap : Double, max_gaps : Int32, white : Int32) -> Bool {
  if !finite(gap) || gap < 1.0 || gap > white.min(4094).to_double() {
    return false
  }
  let limit = max_gaps.min(white).to_double()
  let mut previous = 0.0
  let mut count = 1.0
  let mut quotient = gap
  while count <= limit {
    let total = @math.round(gap * count)
    if total <= white.to_double() && (total / count - gap).abs() <= 1.0e-12 {
      return true
    }
    let remainder = quotient - @math.floor(quotient)
    if remainder == 0.0 {
      return false
    }
    quotient = 1.0 / remainder
    let next = @math.floor(quotient) * count + previous
    previous = count
    count = next
  }
  false
}

///|
/// Validate externally assembled summaries before exporting numeric tables.
/// This checks domain and internal arithmetic, not provenance or statistical meaning.
pub fn RqaSummary::validate(self : RqaSummary) -> Result[Unit, RqaError] {
  if self.recurrent < 0 ||
    self.eligible < self.recurrent ||
    self.eligible > 1048576 {
    return Err(Invalid("summary counts"))
  }
  let expected = if self.eligible == 0 {
    None
  } else {
    Some(self.recurrent.to_double() / self.eligible.to_double())
  }
  match (self.recurrence_rate, expected) {
    (None, None) => ()
    (Some(a), Some(b)) =>
      if !finite(a) || a < 0.0 || a > 1.0 || (a - b).abs() > 1.0e-12 {
        return Err(Invalid("summary recurrence rate"))
      }
    _ => return Err(Invalid("summary undefined recurrence rate"))
  }
  if !valid_lines(
      self.recurrent,
      self.determinism,
      self.longest_diagonal,
      self.mean_diagonal,
      self.diagonal_entropy,
    ) ||
    !valid_lines(
      self.recurrent,
      self.laminarity,
      self.longest_vertical,
      self.trapping_time,
      self.vertical_entropy,
    ) {
    return Err(Invalid("summary line aggregates"))
  }
  match (self.mean_diagonal, self.divergence) {
    (None, None) => ()
    (Some(_), Some(divergence)) =>
      if !finite(divergence) ||
        divergence <= 0.0 ||
        divergence > 1.0 ||
        (divergence - 1.0 / self.longest_diagonal.to_double()).abs() > 1.0e-12 {
        return Err(Invalid("summary diagonal consistency"))
      }
    _ => return Err(Invalid("summary diagonal presence"))
  }
  let occupied = if self.recurrent == 0 {
    0
  } else {
    self.longest_diagonal.max(1)
  }
  let height = (1048576 / occupied.max(1)).min(4096)
  let max_gaps = self.max_vertical_runs() - occupied
  let mut min_height = self.longest_diagonal.max(self.longest_vertical)
  if max_gaps < 0 ||
    self.max_diagonal_runs() < self.longest_vertical ||
    min_height > height {
    return Err(Invalid("summary line geometry"))
  }
  if self.mean_return_gap is Some(gap) {
    if gap > (height - self.min_gap_anchors()).to_double() ||
      !valid_gap_mean(gap, max_gaps, self.eligible - self.recurrent) {
      return Err(Invalid("summary return gap"))
    }
    min_height = min_height.max(
      @math.ceil(gap).to_int() + self.min_gap_anchors(),
    )
  }
  if !self.fits_matrix(min_height) {
    return Err(Invalid("summary line capacity"))
  }
  Ok(())
}
