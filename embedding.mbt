///|
/// Forward delay coordinates: row i contains x[i + k*delay].
pub fn embed(
  series : Array[Double],
  dimension : Int32,
  delay : Int32,
) -> Result[Trajectory, RqaError] {
  if dimension < 1 || dimension > 64 || delay < 1 || delay > 4096 {
    return Err(Invalid("embedding dimension/delay"))
  }
  if series.length() > 262144 {
    return Err(Limit("embedding input"))
  }
  for x in series {
    if !valid_number(x) {
      return Err(Numeric("embedding observation"))
    }
  }
  let span = (dimension - 1) * delay
  if span >= series.length() {
    return Err(Invalid("insufficient embedding observations"))
  }
  let n = series.length() - span
  if n > 4096 {
    return Err(Limit("embedded samples"))
  }
  let values = Array::makei(n * dimension, fn(p) {
    series[p / dimension + p % dimension * delay]
  })
  Ok({ samples: n, dimensions: dimension, values, })
}

///|
pub fn Trajectory::slice(
  self : Trajectory,
  start : Int32,
  length : Int32,
) -> Result[Trajectory, RqaError] {
  if start < 0 ||
    length < 1 ||
    start > self.samples ||
    length > self.samples - start {
    return Err(Invalid("trajectory slice"))
  }
  Ok({
    samples: length,
    dimensions: self.dimensions,
    values: Array::makei(length * self.dimensions, fn(k) {
      self.values[start * self.dimensions + k]
    }),
  })
}

///|
/// Population z-scaling; constant coordinates map to zero.
pub fn Trajectory::standardize(
  self : Trajectory,
) -> Result[Trajectory, RqaError] {
  let output = self.values.copy()
  let count = self.samples.to_double()
  for axis in 0..<self.dimensions {
    let tail : Array[Double] = []
    let mut negative_sum = 0.0
    for row in 0..<self.samples {
      negative_sum = accumulate_expansion(
        negative_sum,
        -self.values[row * self.dimensions + axis],
        tail,
      )
    }
    let mut scale = 0.0
    for row in 0..<self.samples {
      let index = row * self.dimensions + axis
      let value = self.values[index]
      let split = 134217729.0 * value
      let upper = split - (split - value)
      let parts = tail.copy()
      let partial = accumulate_expansion(negative_sum, upper * count, parts)
      let total = accumulate_expansion(partial, (value - upper) * count, parts)
      output[index] = rounded_sum(total, parts)
      scale = scale.max(output[index].abs())
    }
    if scale == 0.0 {
      continue
    }
    let squares : Array[Double] = []
    let mut sum = 0.0
    for row in 0..<self.samples {
      let ratio = output[row * self.dimensions + axis] / scale
      sum = accumulate_expansion(sum, ratio * ratio, squares)
    }
    let deviation = (rounded_sum(sum, squares) / count).sqrt()
    let denominator = scale * deviation
    for row in 0..<self.samples {
      let index = row * self.dimensions + axis
      output[index] = if denominator < 2.2250738585072014e-308 {
        output[index] / scale / deviation
      } else {
        output[index] / denominator
      }
    }
  }
  Ok({ samples: self.samples, dimensions: self.dimensions, values: output, })
}
