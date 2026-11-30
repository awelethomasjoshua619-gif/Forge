import 'dart:convert';
import 'dart:io';

/// Lightweight translation service using MyMemory public API (free, no key needed).
/// Falls back gracefully on network errors.
///
/// Usage:
///   final result = await TranslateService.translate(text: 'Hello', to: 'fr');
class TranslateService {
  TranslateService._();

  static final _client = HttpClient();

  /// Translate [text] to language code [to] from language [from].
  /// Returns the translated string, or the original on failure.
  static Future<String> translate({
    required String text,
    required String to,
    String from = 'en',
  }) async {
    if (text.trim().isEmpty) return text;
    if (to == from || to == 'en' && from == 'en') return text;

    try {
      final langPair = '$from|$to';
      final encodedText = Uri.encodeComponent(text);
      final uri = Uri.parse(
        'https://api.mymemory.translated.net/get?q=$encodedText&langpair=$langPair',
      );

      _client.connectionTimeout = const Duration(seconds: 8);
      final request = await _client.getUrl(uri);
      final response = await request.close().timeout(const Duration(seconds: 10));

      if (response.statusCode != 200) return text;

      final body = await response.transform(utf8.decoder).join();
      final json = jsonDecode(body) as Map<String, dynamic>;
      final translated =
          (json['responseData'] as Map<String, dynamic>?)?['translatedText'] as String?;

      return (translated != null && translated.isNotEmpty) ? translated : text;
    } catch (_) {
      return text; // Gracefully return original on any error
    }
  }

  /// Detect the likely language of [text] using MyMemory's context.
  /// Returns a BCP-47 code (e.g. 'fr', 'es', 'ar') or 'en' on failure.
  static Future<String> detect(String text) async {
    if (text.trim().isEmpty) return 'en';
    try {
      final encodedText = Uri.encodeComponent(text.length > 50 ? text.substring(0, 50) : text);
      final uri = Uri.parse(
        'https://api.mymemory.translated.net/get?q=$encodedText&langpair=autodetect|en',
      );
      final request = await _client.getUrl(uri);
      final response = await request.close().timeout(const Duration(seconds: 8));
      if (response.statusCode != 200) return 'en';
      final body = await response.transform(utf8.decoder).join();
      final json = jsonDecode(body) as Map<String, dynamic>;
      // MyMemory returns detected lang in matches[0].source
      final matches = json['matches'] as List<dynamic>?;
      if (matches != null && matches.isNotEmpty) {
        final src = (matches.first as Map<String, dynamic>)['source'] as String?;
        if (src != null && src.length >= 2) return src.substring(0, 2).toLowerCase();
      }
      return 'en';
    } catch (_) {
      return 'en';
    }
  }
}
