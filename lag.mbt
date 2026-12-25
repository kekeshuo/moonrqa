///|
#derive(Debug, Eq)
pub(all) struct LagPoint {
  lag : Int32
  recurrent : Int32
  eligible : Int32
  rate : Double?
}

///|
pub extend LagPoint with @debug.Debug::{to_repr}

///|
pub extend LagPoint with Eq::{equal, not_equal}

///|
/// Positive lag compares A[i] against B[i+lag]; no clock alignment is inferred.
pub fn Recurrence::lag_profile(
  self : Recurrence,
  minimum : Int32,
  maximum : Int32,
) -> Result[Array[LagPoint], RqaError] {
  if minimum > maximum ||
    minimum < -4096 ||
    maximum > 4096 ||
    maximum - minimum > 8192 {
    return Err(Invalid("lag profile range"))
  }
  let out : Array[LagPoint] = []
  for lag = minimum; lag <= maximum; lag = lag + 1 {
    let mut recurrent = 0
    let mut eligible = 0
    for i in 0..<self.height {
      let j = i + lag
      if j >= 0 && j < self.width {
        let p = i * self.width + j
        if self.mask[p] {
          eligible += 1
          if self.bits[p] {
            recurrent += 1
          }
        }
      }
    }
    out.push({
      lag,
      recurrent,
      eligible,
      rate: if eligible == 0 {
        None
      } else {
        Some(recurrent.to_double() / eligible.to_double())
      },
    })
  }
  Ok(out)
}

///|
fn LagPoint::valid_counts(self : LagPoint) -> Bool {
  self.lag >= -4096 &&
  self.lag <= 4096 &&
  self.recurrent >= 0 &&
  self.eligible >= self.recurrent &&
  self.eligible <= 4096 - self.lag.abs() &&
  self.eligible * (self.eligible + self.lag.abs()) <= 1048576
}

///|
/// None if every requested lag has no eligible pairs. Ties prefer greater support,
/// then smaller absolute lag, then the smaller signed lag.
pub fn best_lag(profile : Array[LagPoint]) -> Int32? {
  let mut best : LagPoint? = None
  for p in profile {
    if !p.valid_counts() || p.eligible == 0 {
      continue
    }
    guard p.rate is Some(rate) else { continue }
    if !finite(rate) ||
      rate < 0.0 ||
      rate > 1.0 ||
      (rate - p.recurrent.to_double() / p.eligible.to_double()).abs() > 1.0e-12 {
      continue
    }
    match best {
      None => best = Some(p)
      Some(old) => {
        let current = p.recurrent * old.eligible
        let previous = old.recurrent * p.eligible
        if current > previous ||
          (
            current == previous &&
            (
              p.eligible > old.eligible ||
              (
                p.eligible == old.eligible &&
                (
                  p.lag.abs() < old.lag.abs() ||
                  (p.lag.abs() == old.lag.abs() && p.lag < old.lag)
                )
              )
            )
          ) {
          best = Some(p)
        }
      }
    }
  }
  best.map(fn(x) { x.lag })
}
