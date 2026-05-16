// Pure function: maps current accuracy to a short motivational message.
// Strings live in presentation per [[Flutter Rules]] — domain stays
// localisation-free. See research.md R16 for bucket choice.

// Bucket boundaries (half-open intervals, lower inclusive).
const double _bucket1End = 0.30;
const double _bucket2End = 0.60;
const double _bucket3End = 0.80;
const double _bucket4End = 0.95;

/// Returns `null` when there are no answers yet (drives the
/// zero-state UI on the progress screen), otherwise a Russian
/// motivational message based on which accuracy bucket the value
/// falls into. Same input → same output (pure).
String? motivationFor(double? accuracy) {
  if (accuracy == null) return null;
  if (accuracy < _bucket1End) return 'Не сдавайся, продолжай!';
  if (accuracy < _bucket2End) return 'Хороший старт, идёшь в нужную сторону';
  if (accuracy < _bucket3End) return 'Уверенный прогресс!';
  if (accuracy < _bucket4End) return 'Отлично идёшь, держи темп';
  return 'Мастер слов';
}
