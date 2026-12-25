///|
fn coupling(
  reference : @rqa.Trajectory,
  delayed : @rqa.Trajectory,
) -> Result[Json, @rqa.RqaError] {
  let cross = match
    @rqa.cross_recurrence(reference, delayed, 0.0, @rqa.Manhattan, 1048576) {
    Err(error) => return Err(error)
    Ok(matrix) => matrix
  }
  let profile = cross.lag_profile(-2, 2).unwrap()
  guard @rqa.best_lag(profile) is Some(lag) else {
    return Err(@rqa.Invalid("no supported lag"))
  }
  let left = (-lag).max(0)
  let right = lag.max(0)
  let overlap = (reference.len() - left).min(delayed.len() - right)
  let aligned_first = reference.slice(left, overlap).unwrap()
  let aligned_second = delayed.slice(right, overlap).unwrap()
  let budget = overlap * overlap
  let first = @rqa.recurrence(aligned_first, 0.0, @rqa.Chebyshev, 0, budget).unwrap()
  let second = @rqa.recurrence(aligned_second, 0.0, @rqa.Chebyshev, 0, budget).unwrap()
  let joint = @rqa.joint_recurrence([first, second]).unwrap()
  let agreement = @rqa.recurrence_agreement(first, second).unwrap()
  Ok(
    Json::object({
      "workflow": @json.to_json("coupling"),
      "best_lag": @json.to_json(lag),
      "joint": joint.quantify(2, 2).unwrap().to_json(),
      "common_eligible": @json.to_json(agreement.common_eligible),
      "jaccard": match agreement.jaccard {
        None => Json::null()
        Some(value) => Json::number(value)
      },
      "profile_csv": @json.to_json(@rqa.lags_csv(profile).unwrap()),
    }),
  )
}

///|
fn main {
  let reference = @rqa.embed([0.0, 1.0, 2.0, 0.0, 1.0, 2.0], 1, 1).unwrap()
  let delayed = @rqa.embed([9.0, 0.0, 1.0, 2.0, 0.0, 1.0, 2.0], 1, 1).unwrap()
  println(coupling(reference, delayed).unwrap().stringify())
}
