/// User-intent direction of a committed swipe.
///
/// Distinct from [Answer]: a swipe is the user's *claim*, while
/// [Answer] is the *outcome* once compared against ground truth.
/// Lives in domain so both the UI (which produces it) and the notifier
/// (which consumes it) can import without crossing layers.
enum SwipeDirection { left, right }
