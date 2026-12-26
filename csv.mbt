///|
/// Numeric CSV dialect: comma delimiter, optional first header, LF/CRLF.
/// Quotes, missing cells and blank records are rejected; one trailing newline is allowed.
pub fn trajectory_csv(
  text : String,
  header : Bool,
) -> Result[Trajectory, RqaError] {
  if text.length() > 2097152 {
    return Err(Limit("CSV text size"))
  }
  let first = if header { 1 } else { 0 }
  let max_lines = 4096 + first
  let lines = text.split("\n").take(max_lines + 2).to_array()
  let last = lines.length() - 1
  if last >= 0 && lines[last].length() == 0 {
    ignore(lines.pop())
  }
  if lines.length() <= first || lines.length() > max_lines {
    return Err(Limit("CSV data rows"))
  }
  for index, line in lines {
    if line.find("\r") is Some(position) &&
      (position + 1 != line.length() || index == last) {
      return Err(Invalid("CSV bare carriage return at line \{index+1}"))
    }
  }
  let rows : Array[Array[Double]] = []
  let mut width = 0
  if header {
    let fields = lines[0].trim().split(",").take(65).to_array()
    width = fields.length()
    if width > 64 {
      return Err(Invalid("CSV header width"))
    }
    for field in fields {
      let clean = field.trim()
      if clean.length() == 0 || clean.contains("\"") {
        return Err(Invalid("CSV header field"))
      }
    }
  }
  for line in first..<lines.length() {
    let clean = lines[line].trim()
    if clean.length() == 0 {
      return Err(Invalid("CSV blank record at line \{line+1}"))
    }
    let fields = clean.split(",").take(65).to_array()
    if width == 0 {
      width = fields.length()
    }
    if width < 1 || width > 64 || fields.length() != width {
      return Err(Invalid("CSV width at line \{line+1}"))
    }
    let row : Array[Double] = []
    for field in fields {
      let token = field.trim()
      if token.length() == 0 || token.contains("\"") {
        return Err(Invalid("CSV numeric field at line \{line+1}"))
      }
      guard csv_decimal_text(token) is Some(number) else {
        return Err(Invalid("CSV number at line \{line+1}"))
      }
      let value = coordinate_decimal(number, @string.parse_double(number)) catch {
        _ => return Err(Invalid("CSV number at line \{line+1}"))
      }
      if !valid_number(value) {
        return Err(Numeric("CSV coordinate at line \{line+1}"))
      }
      row.push(value)
    }
    rows.push(row)
  }
  trajectory(rows)
}

///|
fn csv_decimal_text(token : StringView) -> StringView? {
  if !token.contains("_") {
    return Some(token)
  }
  for index in 0..<token.length() {
    if token[index] == '_' {
      guard index > 0 &&
        index + 1 < token.length() &&
        token[index - 1] is ('0'..<='9') &&
        token[index + 1] is ('0'..<='9') else {
        return None
      }
    }
  }
  Some(token.replace_all(old="_", new="")[:])
}

///|
const LONG_DECIMAL_DIGITS : Int32 = 32768

///|
fn coordinate_decimal(token : StringView, parsed : Double) -> Double raise {
  if token.length() < LONG_DECIMAL_DIGITS {
    return parsed
  }
  guard token.find_by(ch => ch == 'e' || ch == 'E') is Some(split) else {
    return parsed
  }
  let mantissa = token[:split].trim_start(chars="+-")
  let power = token[split + 1:]
  let point = mantissa.find(".").unwrap_or(mantissa.length())
  let digits = mantissa.replace_all(old=".", new="")
  let significant = digits.trim_start(chars="0")
  if significant.is_empty() {
    return parsed
  }
  let mut exponent = 0
  for digit in power.trim_start(chars="+-").iter() {
    if exponent > token.length() + 400 {
      break
    }
    exponent = exponent * 10 + (digit.to_int() - '0')
  }
  if power.has_prefix("-") {
    exponent = -exponent
  }
  let adjusted = exponent + point - (digits.length() - significant.length())
  let sign = if token.has_prefix("-") { "-" } else { "" }
  let fraction = significant.trim_end(chars="0")
  @string.parse_double("\{sign}0.\{fraction}e\{adjusted}")
}

///|
fn coordinate_text(value : Double) -> String {
  let text = value.to_string()
  if text.has_suffix("000") &&
    !text.contains("e") &&
    !text.contains("E") &&
    !text.contains(".") {
    let digits = text.trim_end(chars="0")
    return "\{digits}e\{text.length() - digits.length()}"
  }
  if text.has_prefix("0.000") || text.has_prefix("-0.000") {
    let sign = if value < 0.0 { "-" } else { "" }
    let decimals = text[sign.length() + 2:]
    let digits = decimals.trim_start(chars="0")
    return "\{sign}\{digits}e-\{decimals.length()}"
  }
  text
}

///|
/// Round-trip numeric CSV without a header. Double formatting is locale independent.
pub fn Trajectory::to_csv(self : Trajectory) -> String {
  let out = StringBuilder()
  for i in 0..<self.samples {
    for k in 0..<self.dimensions {
      if k > 0 {
        out.write_string(",")
      }
      out.write_string(coordinate_text(self.values[i * self.dimensions + k]))
    }
    out.write_string("\n")
  }
  out.to_string()
}
