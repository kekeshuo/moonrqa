///|
/// External-package regression: never import private implementation details.
fn discard_json_snapshot(value : @json.Json) -> Unit {
  match value {
    Array(items) => {
      for item in items {
        match item {
          Array(row) => row.clear()
          _ => ()
        }
      }
      items.clear()
    }
    Object(items) => items.clear()
    _ => ()
  }
}

///|
fn main {
  let input = [[0.0], [1.0], [2.0]]
  let t = @rqa.trajectory(input).unwrap()
  input[0][0] = 99.0
  input[1].clear()
  input.clear()
  assert_eq(t.rows(), [[0.0], [1.0], [2.0]])
  let coordinates = [0]
  let selected = t.select_dimensions(coordinates).unwrap()
  coordinates[0] = 63
  coordinates.clear()
  let series = [0.0, 1.0, 2.0]
  let embedded = @rqa.embed(series, 1, 1).unwrap()
  series[0] = 99.0
  series.clear()
  let trajectories = [
    t,
    selected,
    embedded,
    t.slice(0, 2).unwrap(),
    t.standardize().unwrap(),
    t.detrend().unwrap(),
    t.decimate(2, 0).unwrap(),
    @rqa.trajectory_csv("0\n1\n2", false).unwrap(),
    @rqa.trajectory_json("[[0],[1],[2]]").unwrap(),
  ]
  for trajectory in trajectories {
    let expected = trajectory.rows()
    let shape = (trajectory.len(), trajectory.dimension())
    let before = @rqa.recurrence(trajectory, 0.0, Chebyshev, 0, 9).unwrap()
    let rows = trajectory.rows()
    rows[0][0] = 1.0e101
    rows[0].clear()
    rows.clear()
    let point = trajectory.point(0).unwrap()
    point[0] = 99.0
    point.clear()
    discard_json_snapshot(trajectory.to_json())
    assert_eq(trajectory.rows(), expected)
    assert_eq((trajectory.len(), trajectory.dimension()), shape)
    assert_eq(
      @rqa.recurrence(trajectory, 0.0, Chebyshev, 0, 9).unwrap(),
      before,
    )
  }
  assert_eq(@rqa.recurrence(t, 0.0, Chebyshev, 0, 9).unwrap().counts(), (0, 6))
  let pairwise = @rqa.distances(t, t, Chebyshev, 9).unwrap()
  pairwise[0][0] = 999.0
  pairwise[0].clear()
  pairwise.clear()
  assert_eq(@rqa.distances(t, t, Chebyshev, 9).unwrap(), [
    [0.0, 1.0, 2.0],
    [1.0, 0.0, 1.0],
    [2.0, 1.0, 0.0],
  ])
  let source = [[0, 1], [1, -1]]
  let r = @rqa.recurrence_from_rows(source).unwrap()
  source[0][0] = -1
  source[0].clear()
  source.clear()
  assert_eq(r.counts(), (2, 3))
  let choice = @rqa.recurrence_at_rate(t, 0.4, Chebyshev, 0, 9).unwrap()
  let members = [r, r]
  let joint = @rqa.joint_recurrence(members).unwrap()
  let union = @rqa.union_recurrence(members).unwrap()
  members.clear()
  let matrices = [
    r,
    r.transpose(),
    r.crop(0, 0, 2, 2).unwrap(),
    r.exclude_band(0).unwrap(),
    joint,
    union,
    choice.matrix,
    @rqa.cross_recurrence(t, t, 0.0, Chebyshev, 9).unwrap(),
    @rqa.recurrence(t, 0.0, Chebyshev, 0, 9).unwrap(),
  ]
  for matrix in matrices {
    let expected = matrix.rows()
    let counts = matrix.counts()
    let rate = matrix.rate()
    let summary = matrix.quantify(1, 1).unwrap()
    let shape = matrix.shape()
    let rows = matrix.rows()
    rows[0][0] = -1
    rows[0].clear()
    rows.clear()
    for
      histogram in [
        matrix.diagonal_histogram(),
        matrix.vertical_histogram(),
        matrix.horizontal_histogram(),
        matrix.return_histogram(),
      ] {
      histogram[0] = 999
      histogram.clear()
      histogram.push(999)
    }
    let blocks = matrix.block_densities(1, 1).unwrap()
    blocks.clear()
    let profile = matrix.lag_profile(0, 0).unwrap()
    profile.clear()
    discard_json_snapshot(matrix.to_json())
    let transposed = matrix.transpose().rows()
    transposed[0].clear()
    transposed.clear()
    assert_eq(matrix.rows(), expected)
    assert_eq(matrix.shape(), shape)
    assert_eq(matrix.counts(), counts)
    assert_eq(matrix.rate(), rate)
    assert_eq(matrix.quantify(1, 1).unwrap(), summary)
  }
  assert_eq(choice.matrix.rate(), Some(choice.achieved_rate))
  assert_eq(r.rows(), [[0, 1], [1, -1]])
  println(
    "ownership: 9 trajectory paths, 9 recurrence paths, input/output/nested snapshots stable",
  )
}
