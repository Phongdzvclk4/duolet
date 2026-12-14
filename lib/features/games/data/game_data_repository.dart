import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class TruthCard {
  const TruthCard(this.level, this.kind, this.text);
  final int level;
  final String kind;
  final String text;
}

class GameData {
  const GameData(this.truthCards, this.drinkingCards);
  final List<TruthCard> truthCards;
  final List<String> drinkingCards;
}

final gameDataProvider = FutureProvider<GameData>((ref) async {
  final contents = await Future.wait([
    rootBundle.loadString('assets/data/truth_or_dare.json'),
    rootBundle.loadString('assets/data/drinking_cards.json'),
  ]);
  final truth = (jsonDecode(contents[0]) as List).map((item) {
    final map = item as Map<String, dynamic>;
    final card = TruthCard(
      map['level'] as int,
      map['kind'] as String,
      map['text'] as String,
    );
    if (card.level < 1 ||
        card.level > 3 ||
        !['truth', 'dare'].contains(card.kind) ||
        card.text.trim().isEmpty) {
      throw const FormatException('Thẻ Truth or Dare không hợp lệ.');
    }
    return card;
  }).toList();
  final drinking = (jsonDecode(contents[1]) as List).cast<String>();
  return GameData(truth, drinking);
});
