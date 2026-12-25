///|
test "coupling clips both lag directions to the common time range" {
  let reference = @rqa.embed([0.0, 1.0, 2.0, 0.0, 3.0, 4.0], 1, 1).unwrap()
  let shifted = @rqa.embed([9.0, 0.0, 1.0, 2.0, 0.0, 3.0], 1, 1).unwrap()
  for
    (first, second, lag) in [(reference, shifted, 1), (shifted, reference, -1)] {
    guard coupling(first, second).unwrap() is Json::Object(fields) else {
      abort("report")
    }
    assert_eq(fields.get("best_lag"), Some(Json::number(lag.to_double())))
    assert_eq(fields.get("common_eligible"), Some(Json::number(20.0)))
    assert_eq(fields.get("jaccard"), Some(Json::number(1.0)))
  }
}

///|
test "coupling returns null for empty unions and propagates shape errors" {
  let unique = @rqa.embed([0.0, 1.0, 2.0], 1, 1).unwrap()
  guard coupling(unique, unique).unwrap() is Json::Object(fields) else {
    abort("report")
  }
  assert_eq(fields.get("jaccard"), Some(Json::null()))
  let pair = @rqa.trajectory([[0.0, 1.0]]).unwrap()
  assert_true(coupling(unique, pair) is Err(@rqa.Invalid(_)))
}
