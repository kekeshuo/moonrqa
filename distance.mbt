///|
fn addition_error(left : Double, right : Double, sum : Double) -> Double {
  if left.abs() >= right.abs() {
    left - sum + right
  } else {
    right - sum + left
  }
}

///|
fn accumulate_expansion(
  total : Double,
  value : Double,
  tail : Array[Double],
) -> Double {
  let mut term = value
  let mut kept = 0
  for index in 0..<tail.length() {
    let combined = term + tail[index]
    let residual = addition_error(term, tail[index], combined)
    if residual != 0.0 {
      tail[kept] = residual
      kept += 1
    }
    term = combined
  }
  tail.truncate(kept)
  let next = total + term
  let error = addition_error(total, term, next)
  if error != 0.0 {
    tail.push(error)
  }
  next
}

///|
fn rounded_sum(leading : Double, tail : Array[Double]) -> Double {
  let mut total = leading
  for index = tail.length() - 1; index >= 0; index = index - 1 {
    let next = total + tail[index]
    let remainder = addition_error(total, tail[index], next)
    total = next
    if remainder != 0.0 {
      if index > 0 && (tail[index - 1] > 0.0) == (remainder > 0.0) {
        let adjustment = 2.0 * remainder
        let neighbor = total + adjustment
        if neighbor - total == adjustment {
          return neighbor
        }
      }
      break
    }
  }
  total
}

///|
fn point_distance(
  a : Trajectory,
  i : Int32,
  b : Trajectory,
  j : Int32,
  metric : Metric,
) -> Double {
  let first = i * a.dimensions
  let second = j * b.dimensions
  if a.dimensions == 1 {
    return (a.values[first] - b.values[second]).abs()
  }
  let mut factor = 1.0
  if metric != Manhattan {
    let mut maximum = 0.0
    for axis in 0..<a.dimensions {
      maximum = maximum.max(
        (a.values[first + axis] - b.values[second + axis]).abs(),
      )
    }
    if metric == Chebyshev || maximum == 0.0 {
      return maximum
    }
    if maximum < 1.0e-100 {
      factor = @math.scalbn(1.0, 600)
    }
  }
  let mut total = 0.0
  let tail : Array[Double] = []
  for k in 0..<a.dimensions {
    let delta = (a.values[first + k] - b.values[second + k]).abs() * factor
    let term = if metric == Euclidean { delta * delta } else { delta }
    total = accumulate_expansion(total, term, tail)
  }
  let sum = rounded_sum(total, tail)
  match metric {
    Euclidean => sum.sqrt() / factor
    _ => sum
  }
}

///|
pub fn distance(
  a : Trajectory,
  i : Int32,
  b : Trajectory,
  j : Int32,
  metric : Metric,
) -> Result[Double, RqaError] {
  if a.dimensions != b.dimensions {
    return Err(Invalid("coordinate dimension mismatch"))
  }
  if i < 0 || i >= a.samples || j < 0 || j >= b.samples {
    return Err(Invalid("distance sample index"))
  }
  Ok(point_distance(a, i, b, j, metric))
}

///|
/// Pairwise distance grid; the caller explicitly caps cell allocation.
pub fn distances(
  a : Trajectory,
  b : Trajectory,
  metric : Metric,
  max_cells : Int32,
) -> Result[Array[Array[Double]], RqaError] {
  if a.dimensions != b.dimensions {
    return Err(Invalid("coordinate dimension mismatch"))
  }
  if max_cells < 1 || max_cells > 1048576 || a.samples > max_cells / b.samples {
    return Err(Limit("distance cell budget"))
  }
  Ok(
    Array::makei(a.samples, fn(i) {
      Array::makei(b.samples, fn(j) { point_distance(a, i, b, j, metric) })
    }),
  )
}
