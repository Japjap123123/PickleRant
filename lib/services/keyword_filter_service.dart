import '../core/constants/app_constants.dart';

class KeywordAnalysisResult {
  final bool isLikelyPickleball;
  final bool hasBannedWords;
  final List<String> matchedPickleballKeywords;
  final List<String> matchedBannedWords;

  const KeywordAnalysisResult({
    required this.isLikelyPickleball,
    required this.hasBannedWords,
    this.matchedPickleballKeywords = const [],
    this.matchedBannedWords = const [],
  });

  bool get shouldFlagPending => !isLikelyPickleball || hasBannedWords;
}

class KeywordFilterService {
  const KeywordFilterService();

  /// Scans text (case-insensitive, whole-word) for pickleball keywords.
  bool isLikelyPickleball(String text) {
    if (text.trim().isEmpty) return false;
    final lower = text.toLowerCase();

    for (final kw in AppConstants.pickleballKeywords) {
      final pattern = r'\b' + RegExp.escape(kw.toLowerCase()) + r'\b';
      if (RegExp(pattern).hasMatch(lower)) {
        return true;
      }
    }
    return false;
  }

  /// Scans text (case-insensitive, whole-word) for prohibited words.
  bool containsBannedWords(String text) {
    if (text.trim().isEmpty) return false;
    final lower = text.toLowerCase();

    for (final word in AppConstants.bannedKeywords) {
      final pattern = r'\b' + RegExp.escape(word.toLowerCase()) + r'\b';
      if (RegExp(pattern).hasMatch(lower)) {
        return true;
      }
    }
    return false;
  }

  /// Analyzes both title and body to produce a comprehensive check.
  KeywordAnalysisResult analyze(String title, String body) {
    final combined = '$title $body'.toLowerCase();

    final matchedPickleball = <String>[];
    for (final kw in AppConstants.pickleballKeywords) {
      final pattern = r'\b' + RegExp.escape(kw.toLowerCase()) + r'\b';
      if (RegExp(pattern).hasMatch(combined)) {
        matchedPickleball.add(kw);
      }
    }

    final matchedBanned = <String>[];
    for (final word in AppConstants.bannedKeywords) {
      final pattern = r'\b' + RegExp.escape(word.toLowerCase()) + r'\b';
      if (RegExp(pattern).hasMatch(combined)) {
        matchedBanned.add(word);
      }
    }

    return KeywordAnalysisResult(
      isLikelyPickleball: matchedPickleball.isNotEmpty,
      hasBannedWords: matchedBanned.isNotEmpty,
      matchedPickleballKeywords: matchedPickleball,
      matchedBannedWords: matchedBanned,
    );
  }
}
