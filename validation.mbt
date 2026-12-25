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
  let rare = 1.0 / lines
  let common = 1.0 - rare
  let least_entropy = -(rare * @math.ln(rare) + common * @math.ln(common))
  let categories = lines.min(longest.to_double() - minimum + 1.0)
  entropy + 1.0e-12 >= least_entropy &&
  entropy <= @math.ln(categories) + 1.0e-12
}

///|
fn valid_gap_mean(gap : Double, recurrent : Int32, white : Int32) -> Bool {
  if !finite(gap) || gap < 1.0 || gap > white.min(4094).to_double() {
    return false
  }
  let limit = (recurrent - 1).min(white).to_double()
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
  if self.mean_return_gap is Some(gap) {
    if !valid_gap_mean(gap, self.recurrent, self.eligible - self.recurrent) {
      return Err(Invalid("summary return gap"))
    }
  }
  Ok(())
}
