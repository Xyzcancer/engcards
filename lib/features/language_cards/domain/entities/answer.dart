/// Outcome of a single resolved swipe.
///
/// A snap-back release is NOT an [Answer] — it produces no history entry.
enum Answer {
  /// The user's swipe matched the card's ground truth (right swipe on a
  /// correct pair, or left swipe on a wrong pair).
  right,

  /// The user's swipe contradicted the card's ground truth.
  wrong,
}
