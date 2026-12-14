import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

final personalFoodProvider =
    AsyncNotifierProvider<PersonalFoodController, List<String>>(
      PersonalFoodController.new,
    );

/// Local-only, non-critical list. Migrate to users/{uid}/lists for cloud sync.
class PersonalFoodController extends AsyncNotifier<List<String>> {
  static const storageKey = 'games.foods.v1';

  @override
  Future<List<String>> build() async {
    final saved = await SharedPreferencesAsync().getStringList(storageKey);
    if (saved != null) return List.unmodifiable(saved);
    final json = await rootBundle.loadString('assets/data/food_options.json');
    return List.unmodifiable((jsonDecode(json) as List).cast<String>());
  }

  Future<void> save(List<String> foods) async {
    if (foods.length > 12 ||
        foods.any((s) => s.trim().isEmpty || s.length > 40)) {
      throw ArgumentError('Danh sách tối đa 12 món, mỗi tên tối đa 40 ký tự.');
    }
    await SharedPreferencesAsync().setStringList(storageKey, foods);
    if (ref.mounted) state = AsyncData(List.unmodifiable(foods));
  }
}
