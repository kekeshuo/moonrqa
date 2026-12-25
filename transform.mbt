///|
/// Select coordinates in caller order, including repeated coordinates.
pub fn Trajectory::select_dimensions(
  self : Trajectory,
  indices : Array[Int32],
) -> Result[Trajectory, RqaError] {
  if indices.length() < 1 || indices.length() > 64 {
    return Err(Limit("selected dimensions"))
  }
  for k in indices {
    if k < 0 || k >= self.dimensions {
      return Err(Invalid("selected coordinate index"))
    }
  }
  let dimensions = indices.length()
  Ok({
    samples: self.samples,
    dimensions,
    values: Array::makei(self.samples * dimensions, fn(p) {
      self.values[p / dimensions * self.dimensions + indices[p % dimensions]]
    }),
  })
}

///|
/// Sample positions offset, offset+stride, ... without interpolating observations.
pub fn Trajectory::decimate(
  self : Trajectory,
  stride : Int32,
  offset : Int32,
) -> Result[Trajectory, RqaError] {
  if stride < 1 || stride > 4096 || offset < 0 || offset >= self.samples {
    return Err(Invalid("decimation stride/offset"))
  }
  let samples = (self.samples - 1 - offset) / stride + 1
  Ok({
    samples,
    dimensions: self.dimensions,
    values: Array::makei(samples * self.dimensions, fn(p) {
      self.values[(offset + p / self.dimensions * stride) * self.dimensions +
      p % self.dimensions]
    }),
  })
}

///|
fn add_integer_product(
  total : Double,
  value : Double,
  factor : Double,
  tail : Array[Double],
) -> Double {
  let split = 134217729.0 * value
  let upper = split - (split - value)
  let next = accumulate_expansion(total, upper * factor, tail)
  accumulate_expansion(next, (value - upper) * factor, tail)
}

///|
fn divide_residual(
  total : Double,
  tail : Array[Double],
  high : Double,
  low : Double,
) -> Double {
  let denominator = high + low
  let estimate = rounded_sum(total, tail) / denominator
  if estimate == 0.0 {
    return 0.0
  }
  let partial = add_integer_product(total, -estimate, high, tail)
  let remainder = add_integer_product(partial, -estimate, low, tail)
  let error = rounded_sum(remainder, tail)
  if error == 0.0 {
    return estimate
  }
  let bits = estimate.reinterpret_as_uint64()
  let neighbor = if (error > 0.0) == (estimate > 0.0) {
    (bits + 1UL).reinterpret_as_double()
  } else {
    (bits - 1UL).reinterpret_as_double()
  }
  let midpoint = (estimate - neighbor) * (denominator / 2.0)
  let offset = rounded_sum(
    accumulate_expansion(remainder, midpoint, tail),
    tail,
  )
  if offset == 0.0 {
    if (bits & 1UL) == 0UL {
      estimate
    } else {
      neighbor
    }
  } else if (offset > 0.0) == (error > 0.0) {
    neighbor
  } else {
    estimate
  }
}

///|
/// Remove a least-squares line against integer sample index, independently per coordinate.
/// This is preprocessing, not a forecast. The returned trajectory owns its buffer.
pub fn Trajectory::detrend(self : Trajectory) -> Result[Trajectory, RqaError] {
  let output = Array::make(self.values.length(), 0.0)
  let samples = self.samples
  if samples <= 2 {
    return Ok({ samples, dimensions: self.dimensions, values: output, })
  }
  let span = (samples * samples - 1).to_double()
  let denominator = samples.to_double() * span
  let high = (denominator / 65536.0).to_int().to_double() * 65536.0
  let low = denominator - high
  for axis in 0..<self.dimensions {
    let constant_tail = []
    let moment_tail = []
    let mut constant = 0.0
    let mut moment = 0.0
    for row in 0..<samples {
      let value = self.values[row * self.dimensions + axis]
      let position = (2 * row + 1 - samples).to_double()
      constant = add_integer_product(constant, value, -span, constant_tail)
      moment = add_integer_product(moment, value, position, moment_tail)
    }
    moment_tail.push(moment)
    for row in 0..<samples {
      let index = row * self.dimensions + axis
      let value = self.values[index]
      let factor = (-3 * (2 * row + 1 - samples)).to_double()
      let tail = constant_tail.copy()
      let mut total = add_integer_product(constant, value, high, tail)
      total = add_integer_product(total, value, low, tail)
      for part in moment_tail {
        total = add_integer_product(total, part, factor, tail)
      }
      let residual = divide_residual(total, tail, high, low)
      if !valid_number(residual) {
        return Err(Numeric("detrending exceeds coordinate range"))
      }
      output[index] = residual
    }
  }
  Ok({ samples, dimensions: self.dimensions, values: output, })
}
