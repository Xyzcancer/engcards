import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../data/repositories/cards_data_repository.dart';
import '../domain/repositories/cards_repository.dart';

part 'cards_repository_provider.g.dart';

@Riverpod(keepAlive: true)
CardsRepository cardsRepository(Ref ref) => CardsDataRepository();
