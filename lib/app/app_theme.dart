import 'package:material_ui/material_ui.dart';

final appTheme = ThemeData(
  useMaterial3: true,
  colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFFBA4D67)),
  scaffoldBackgroundColor: const Color(0xFFFFF8F5),
  appBarTheme: const AppBarTheme(
    backgroundColor: Color(0xFFFFF8F5),
    centerTitle: false,
  ),
  inputDecorationTheme: const InputDecorationTheme(
    border: OutlineInputBorder(),
    filled: true,
  ),
);
