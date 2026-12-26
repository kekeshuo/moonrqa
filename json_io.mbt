///|
fn nullable_number(value : Double?) -> Json {
  match value {
    None => Json::null()
    Some(x) => @json.to_json(x)
  }
}

///|
/// JSON trajectory interchange is a rectangular array of finite numeric arrays.
pub fn trajectory_json(text : String) -> Result[Trajectory, RqaError] {
  if text.length() > 2097152 {
    return Err(Limit("JSON text size"))
  }
  let preserve_number_repr = match json_requires_number_repr(text) {
    Ok(preserve) => preserve
    Err(error) => return Err(error)
  }
  let json = @json.parse(
    text,
    reject_duplicate_keys=true,
    preserve_number_repr~,
  ) catch {
    _ => return Err(Invalid("trajectory JSON syntax/depth"))
  }
  let shape_error = Invalid("trajectory JSON must be numeric rows")
  guard json is Json::Array(items) else { return Err(shape_error) }
  if items.length() > 4096 {
    return Err(Limit("trajectory samples must be 1..4096"))
  }
  let rows : Array[Array[Double]] = []
  for item in items {
    guard item is Json::Array(fields) else { return Err(shape_error) }
    if fields.length() > 64 {
      return Err(Limit("dimensions must be 1..64"))
    }
    let row : Array[Double] = []
    for field in fields {
      guard field is Json::Number(value, repr~) else { return Err(shape_error) }
      let coordinate = match repr {
        Some(token) =>
          coordinate_decimal(token, value) catch {
            _ => return Err(Numeric("JSON coordinate out of range"))
          }
        None => value
      }
      row.push(coordinate)
    }
    rows.push(row)
  }
  trajectory(rows)
}

///|
fn json_requires_number_repr(text : String) -> Result[Bool, RqaError] {
  let mut depth = 0
  let mut digits = 0
  let mut preserve = false
  let mut in_string = false
  let mut escaped = false
  for ch in text.iter() {
    if in_string {
      if escaped {
        escaped = false
      } else if ch == '\\' {
        escaped = true
      } else if ch == '"' {
        in_string = false
      }
    } else {
      if ch >= '0' && ch <= '9' {
        digits += 1
        if digits >= LONG_DECIMAL_DIGITS {
          preserve = true
        }
      } else {
        digits = 0
      }
      match ch {
        '"' => in_string = true
        '[' | '{' => {
          depth += 1
          if depth > 4 {
            return Err(Invalid("trajectory JSON syntax/depth"))
          }
        }
        ']' | '}' => if depth > 0 { depth -= 1 }
        _ => ()
      }
    }
  }
  Ok(preserve)
}

///|
pub fn Trajectory::to_json(self : Trajectory) -> Json {
  Json::array(
    Array::makei(self.samples, fn(row) {
      Json::array(
        Array::makei(self.dimensions, fn(axis) {
          let value = self.values[row * self.dimensions + axis]
          Json::number(value, repr=coordinate_text(value))
        }),
      )
    }),
  )
}

///|
pub fn Recurrence::to_json(self : Recurrence) -> Json {
  @json.to_json(self.rows())
}

///|
/// Stable named fields; undefined ratios/means become JSON null, never NaN.
pub fn RqaSummary::to_json(self : RqaSummary) -> Json {
  Json::object({
    "recurrent": @json.to_json(self.recurrent),
    "eligible": @json.to_json(self.eligible),
    "recurrence_rate": nullable_number(self.recurrence_rate),
    "determinism": @json.to_json(self.determinism),
    "laminarity": @json.to_json(self.laminarity),
    "mean_diagonal": nullable_number(self.mean_diagonal),
    "longest_diagonal": @json.to_json(self.longest_diagonal),
    "divergence": nullable_number(self.divergence),
    "diagonal_entropy": @json.to_json(self.diagonal_entropy),
    "trapping_time": nullable_number(self.trapping_time),
    "longest_vertical": @json.to_json(self.longest_vertical),
    "vertical_entropy": @json.to_json(self.vertical_entropy),
    "mean_return_gap": nullable_number(self.mean_return_gap),
  })
}

///|
/// A report is explicit about the exclusion and line-length parameters used.
pub fn analysis_json(
  t : Trajectory,
  threshold : Double,
  metric : Metric,
  theiler : Int32,
  minimum_diagonal : Int32,
  minimum_vertical : Int32,
  max_cells : Int32,
) -> Result[Json, RqaError] {
  let r = match recurrence(t, threshold, metric, theiler, max_cells) {
    Err(e) => return Err(e)
    Ok(r) => r
  }
  let q = match r.quantify(minimum_diagonal, minimum_vertical) {
    Err(e) => return Err(e)
    Ok(q) => q
  }
  let name = match metric {
    Chebyshev => "chebyshev"
    Manhattan => "manhattan"
    Euclidean => "euclidean"
  }
  Ok(
    Json::object({
      "schema": @json.to_json("moonrqa/1"),
      "samples": @json.to_json(t.samples),
      "dimensions": @json.to_json(t.dimensions),
      "threshold": @json.to_json(threshold),
      "metric": @json.to_json(name),
      "theiler": @json.to_json(theiler),
      "minimum_diagonal": @json.to_json(minimum_diagonal),
      "minimum_vertical": @json.to_json(minimum_vertical),
      "summary": q.to_json(),
    }),
  )
}
