// Source of truth: only CORRECT (foreign, translation) pairs.
// Deck composition (which ones become wrong) is generated per session
// by CardsDataRepository — see specs/001-language-cards/research.md R7.
//
// Includes all four illustrative pairs from the assignment plus
// `Table → Стол` and `Tree → Дерево` so the assignment's wrong pairs
// `Ball → Стол` and `Chair → Дерево` can emerge naturally.
//
// Russian translations are capitalized to match the English source —
// dictionary-headword convention, symmetric across both columns.

const List<(String foreign, String translation)> vocabulary = [
  ('Doll', 'Кукла'),
  ('Ball', 'Мяч'),
  ('Window', 'Окно'),
  ('Chair', 'Стул'),
  ('Table', 'Стол'),
  ('Tree', 'Дерево'),
  ('Cat', 'Кошка'),
  ('Dog', 'Собака'),
  ('Book', 'Книга'),
  ('Pen', 'Ручка'),
  ('House', 'Дом'),
  ('Car', 'Машина'),
  ('Apple', 'Яблоко'),
  ('Sun', 'Солнце'),
  ('Moon', 'Луна'),
  ('Water', 'Вода'),
  ('Fire', 'Огонь'),
  ('Bread', 'Хлеб'),
  ('Cup', 'Чашка'),
  ('Door', 'Дверь'),
  ('Floor', 'Пол'),
  ('Sky', 'Небо'),
  ('Bird', 'Птица'),
  ('Fish', 'Рыба'),
];
