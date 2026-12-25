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
/// Remove a least-squares line against integer sample index, independently per coordinate.
/// This is preprocessing, not a forecast. The returned trajectory owns its buffer.
pub fn Trajectory::detrend(self : Trajectory) -> Result[Trajectory, RqaError] {
  let output = self.values.copy()
  let center = (self.samples - 1).to_double() / 2.0
  let mut xx = 0.0
  for i in 0..<self.samples {
    let x = i.to_double() - center
    xx += x * x
  }
  for k in 0..<self.dimensions {
    let anchor = self.values[k]
    let end = self.values[(self.samples - 1) * self.dimensions + k]
    let step = (end - anchor) / (self.samples - 1).max(1).to_double()
    let split = 134217729.0 * step
    let upper = split - (split - step)
    let lower = step - upper
    let mut magnitude = 0.0
    for i in 0..<self.samples {
      let index = i * self.dimensions + k
      let current = self.values[index]
      let delta = current - anchor
      let delta_error = addition_error(current, -anchor, delta)
      let position = i.to_double()
      let trend = step * position
      let trend_error = upper * position - trend + lower * position
      output[index] = delta - trend + (delta_error - trend_error)
      magnitude = magnitude.max(output[index].abs())
    }
    if magnitude == 0.0 || self.samples <= 2 {
      for i in 0..<self.samples {
        output[i * self.dimensions + k] = 0.0
      }
      continue
    }
    // Fit in centered, scaled coordinates: dividing raw subnormal values
    // before centering can erase the mean and leave a spurious residual.
    // A power-of-two scale avoids extra rounding of exactly linear data.
    // Clamp subnormal exponents to the smallest normal scale.
    let exponent = ((magnitude.reinterpret_as_uint64() >> 52).to_int() - 1023).max(
      -1022,
    )
    let scale = @math.scalbn(1.0, exponent)
    let mut sum = 0.0
    let mut adjustment = 0.0
    for i in 0..<self.samples {
      let delta = output[i * self.dimensions + k] / scale
      let next = sum + delta
      adjustment += addition_error(sum, delta, next)
      sum = next
    }
    let mean = (sum + adjustment) / self.samples.to_double()
    let mut xy = 0.0
    let mut error = 0.0
    for i in 0..<self.samples {
      let centered = output[i * self.dimensions + k] / scale - mean
      let term = (i.to_double() - center) * centered
      let next = xy + term
      error += addition_error(xy, term, next)
      xy = next
    }
    let slope = (xy + error) / xx
    for i in 0..<self.samples {
      let centered = output[i * self.dimensions + k] / scale - mean
      let value = (centered - slope * (i.to_double() - center)) * scale
      if !valid_number(value) {
        return Err(Numeric("detrending exceeds coordinate range"))
      }
      output[i * self.dimensions + k] = value
    }
  }
  Ok({ samples: self.samples, dimensions: self.dimensions, values: output, })
}
