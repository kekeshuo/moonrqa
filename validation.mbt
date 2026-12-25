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
fn RqaSummary::max_vertical_runs(self : RqaSummary) -> Int32 {
  guard self.trapping_time is Some(average) else { return self.recurrent }
  let points = @math.round(self.laminarity * self.recurrent.to_double())
  self.recurrent - points.to_int() + @math.round(points / average).to_int()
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
  let max_gaps = self.max_vertical_runs() - occupied
  if max_gaps < 0 {
    return Err(Invalid("summary line geometry"))
  }
  if self.mean_return_gap is Some(gap) {
    if !valid_gap_mean(gap, max_gaps, self.eligible - self.recurrent) {
      return Err(Invalid("summary return gap"))
    }
  }
  Ok(())
}
