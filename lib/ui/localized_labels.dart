import 'package:flutter/widgets.dart';

import '../core/enums.dart';
import '../core/settings.dart';
import '../l10n/generated/app_localizations.dart';
import '../l10n/l10n.dart';

/// Тег локали для `Locale`. `auto` означает системный язык.
Locale? localeFromLanguageTag(String tag) {
  if (tag == 'auto') return null;
  final parts = tag.split('_');
  if (parts.isEmpty || parts.first.isEmpty) return null;
  return parts.length > 1 ? Locale(parts[0], parts[1]) : Locale(parts[0]);
}

/// Обратное преобразование для построения списка доступных языков.
String languageTagFromLocale(Locale locale) => locale.countryCode == null
    ? locale.languageCode
    : '${locale.languageCode}_${locale.countryCode}';

/// Все локали, для которых есть ARB-каталог (кроме псевдо-значения `auto`).
List<String> supportedLanguageTags() {
  final tags = <String>{
    for (final locale in AppLocalizations.supportedLocales)
      languageTagFromLocale(locale),
  }..remove('auto');
  return tags.toList()..sort();
}

String languageLabel(BuildContext context, String tag) =>
    tag == 'auto' ? strings(context).languageAuto : tag;

String accentLabel(BuildContext context, SudokuAccent accent) {
  final l10n = strings(context);
  return switch (accent) {
    SudokuAccent.auto => l10n.accentAuto,
    SudokuAccent.blue => l10n.accentBlue,
    SudokuAccent.teal => l10n.accentTeal,
    SudokuAccent.green => l10n.accentGreen,
    SudokuAccent.yellow => l10n.accentYellow,
    SudokuAccent.orange => l10n.accentOrange,
    SudokuAccent.red => l10n.accentRed,
    SudokuAccent.pink => l10n.accentPink,
    SudokuAccent.purple => l10n.accentPurple,
    SudokuAccent.slate => l10n.accentSlate,
  };
}

/// Короткие подписи сложности для стартового экрана и диалога печати.
String shortDifficultyLabel(
  BuildContext context,
  DifficultyCategory difficulty,
) {
  final l10n = strings(context);
  return switch (difficulty) {
    DifficultyCategory.easy => l10n.easy,
    DifficultyCategory.medium => l10n.medium,
    DifficultyCategory.hard => l10n.hard,
    DifficultyCategory.veryHard => l10n.veryHard,
    DifficultyCategory.custom => l10n.custom,
    DifficultyCategory.unknown => l10n.unknownDifficulty,
  };
}

/// Полные подписи сложности (аналог `DifficultyCategory::to_translated_string`).
///
/// `DifficultyCategory.displayName` остаётся канонической английской строкой
/// для JSON-сохранений и настроек — здесь она только заменяется при показе.
String difficultyLabel(BuildContext context, DifficultyCategory difficulty) {
  final l10n = strings(context);
  return switch (difficulty) {
    DifficultyCategory.easy => l10n.easyDifficulty,
    DifficultyCategory.medium => l10n.mediumDifficulty,
    DifficultyCategory.hard => l10n.hardDifficulty,
    DifficultyCategory.veryHard => l10n.veryHardDifficulty,
    DifficultyCategory.custom => l10n.customDifficulty,
    DifficultyCategory.unknown => l10n.unknownDifficulty,
  };
}
