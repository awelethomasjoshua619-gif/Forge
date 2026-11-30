import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

// ── Language Model ─────────────────────────────────────────────────────────────

class ForgeLanguage {
  final String code;      // BCP-47 / ISO 639-1 code used by MyMemory API
  final String name;      // English name
  final String native;    // Native/local name shown in UI
  final String flag;      // Unicode emoji flag

  const ForgeLanguage({
    required this.code,
    required this.name,
    required this.native,
    required this.flag,
  });
}

// ── All World Languages ───────────────────────────────────────────────────────
// 100+ languages with ISO 639-1 codes, all supported by MyMemory free API

const List<ForgeLanguage> kAllLanguages = [
  ForgeLanguage(code: 'en', name: 'English', native: 'English', flag: '🇬🇧'),
  ForgeLanguage(code: 'af', name: 'Afrikaans', native: 'Afrikaans', flag: '🇿🇦'),
  ForgeLanguage(code: 'sq', name: 'Albanian', native: 'Shqip', flag: '🇦🇱'),
  ForgeLanguage(code: 'am', name: 'Amharic', native: 'አማርኛ', flag: '🇪🇹'),
  ForgeLanguage(code: 'ar', name: 'Arabic', native: 'العربية', flag: '🇸🇦'),
  ForgeLanguage(code: 'hy', name: 'Armenian', native: 'Հայերեն', flag: '🇦🇲'),
  ForgeLanguage(code: 'az', name: 'Azerbaijani', native: 'Azərbaycan', flag: '🇦🇿'),
  ForgeLanguage(code: 'eu', name: 'Basque', native: 'Euskara', flag: '🏴'),
  ForgeLanguage(code: 'be', name: 'Belarusian', native: 'Беларуская', flag: '🇧🇾'),
  ForgeLanguage(code: 'bn', name: 'Bengali', native: 'বাংলা', flag: '🇧🇩'),
  ForgeLanguage(code: 'bs', name: 'Bosnian', native: 'Bosanski', flag: '🇧🇦'),
  ForgeLanguage(code: 'bg', name: 'Bulgarian', native: 'Български', flag: '🇧🇬'),
  ForgeLanguage(code: 'ca', name: 'Catalan', native: 'Català', flag: '🏴'),
  ForgeLanguage(code: 'ceb', name: 'Cebuano', native: 'Binisaya', flag: '🇵🇭'),
  ForgeLanguage(code: 'ny', name: 'Chichewa', native: 'Chichewa', flag: '🇲🇼'),
  ForgeLanguage(code: 'zh', name: 'Chinese (Simplified)', native: '中文 (简体)', flag: '🇨🇳'),
  ForgeLanguage(code: 'zh-TW', name: 'Chinese (Traditional)', native: '中文 (繁體)', flag: '🇹🇼'),
  ForgeLanguage(code: 'co', name: 'Corsican', native: 'Corsu', flag: '🇫🇷'),
  ForgeLanguage(code: 'hr', name: 'Croatian', native: 'Hrvatski', flag: '🇭🇷'),
  ForgeLanguage(code: 'cs', name: 'Czech', native: 'Čeština', flag: '🇨🇿'),
  ForgeLanguage(code: 'da', name: 'Danish', native: 'Dansk', flag: '🇩🇰'),
  ForgeLanguage(code: 'nl', name: 'Dutch', native: 'Nederlands', flag: '🇳🇱'),
  ForgeLanguage(code: 'eo', name: 'Esperanto', native: 'Esperanto', flag: '🌍'),
  ForgeLanguage(code: 'et', name: 'Estonian', native: 'Eesti', flag: '🇪🇪'),
  ForgeLanguage(code: 'tl', name: 'Filipino', native: 'Filipino', flag: '🇵🇭'),
  ForgeLanguage(code: 'fi', name: 'Finnish', native: 'Suomi', flag: '🇫🇮'),
  ForgeLanguage(code: 'fr', name: 'French', native: 'Français', flag: '🇫🇷'),
  ForgeLanguage(code: 'fy', name: 'Frisian', native: 'Frysk', flag: '🇳🇱'),
  ForgeLanguage(code: 'gl', name: 'Galician', native: 'Galego', flag: '🇪🇸'),
  ForgeLanguage(code: 'ka', name: 'Georgian', native: 'ქართული', flag: '🇬🇪'),
  ForgeLanguage(code: 'de', name: 'German', native: 'Deutsch', flag: '🇩🇪'),
  ForgeLanguage(code: 'el', name: 'Greek', native: 'Ελληνικά', flag: '🇬🇷'),
  ForgeLanguage(code: 'gu', name: 'Gujarati', native: 'ગુજરાતી', flag: '🇮🇳'),
  ForgeLanguage(code: 'ht', name: 'Haitian Creole', native: 'Kreyòl Ayisyen', flag: '🇭🇹'),
  ForgeLanguage(code: 'ha', name: 'Hausa', native: 'Hausa', flag: '🇳🇬'),
  ForgeLanguage(code: 'haw', name: 'Hawaiian', native: 'ʻŌlelo Hawaiʻi', flag: '🇺🇸'),
  ForgeLanguage(code: 'iw', name: 'Hebrew', native: 'עברית', flag: '🇮🇱'),
  ForgeLanguage(code: 'hi', name: 'Hindi', native: 'हिन्दी', flag: '🇮🇳'),
  ForgeLanguage(code: 'hmn', name: 'Hmong', native: 'Hmoob', flag: '🌏'),
  ForgeLanguage(code: 'hu', name: 'Hungarian', native: 'Magyar', flag: '🇭🇺'),
  ForgeLanguage(code: 'is', name: 'Icelandic', native: 'Íslenska', flag: '🇮🇸'),
  ForgeLanguage(code: 'ig', name: 'Igbo', native: 'Asụsụ Igbo', flag: '🇳🇬'),
  ForgeLanguage(code: 'id', name: 'Indonesian', native: 'Bahasa Indonesia', flag: '🇮🇩'),
  ForgeLanguage(code: 'ga', name: 'Irish', native: 'Gaeilge', flag: '🇮🇪'),
  ForgeLanguage(code: 'it', name: 'Italian', native: 'Italiano', flag: '🇮🇹'),
  ForgeLanguage(code: 'ja', name: 'Japanese', native: '日本語', flag: '🇯🇵'),
  ForgeLanguage(code: 'jw', name: 'Javanese', native: 'Basa Jawa', flag: '🇮🇩'),
  ForgeLanguage(code: 'kn', name: 'Kannada', native: 'ಕನ್ನಡ', flag: '🇮🇳'),
  ForgeLanguage(code: 'kk', name: 'Kazakh', native: 'Қазақ тілі', flag: '🇰🇿'),
  ForgeLanguage(code: 'km', name: 'Khmer', native: 'ភាសាខ្មែរ', flag: '🇰🇭'),
  ForgeLanguage(code: 'rw', name: 'Kinyarwanda', native: 'Ikinyarwanda', flag: '🇷🇼'),
  ForgeLanguage(code: 'ko', name: 'Korean', native: '한국어', flag: '🇰🇷'),
  ForgeLanguage(code: 'ku', name: 'Kurdish', native: 'Kurdî', flag: '🏴'),
  ForgeLanguage(code: 'ky', name: 'Kyrgyz', native: 'Кыргыз тили', flag: '🇰🇬'),
  ForgeLanguage(code: 'lo', name: 'Lao', native: 'ພາສາລາວ', flag: '🇱🇦'),
  ForgeLanguage(code: 'la', name: 'Latin', native: 'Latina', flag: '🏛️'),
  ForgeLanguage(code: 'lv', name: 'Latvian', native: 'Latviešu', flag: '🇱🇻'),
  ForgeLanguage(code: 'lt', name: 'Lithuanian', native: 'Lietuvių', flag: '🇱🇹'),
  ForgeLanguage(code: 'lb', name: 'Luxembourgish', native: 'Lëtzebuergesch', flag: '🇱🇺'),
  ForgeLanguage(code: 'mk', name: 'Macedonian', native: 'Македонски', flag: '🇲🇰'),
  ForgeLanguage(code: 'mg', name: 'Malagasy', native: 'Malagasy', flag: '🇲🇬'),
  ForgeLanguage(code: 'ms', name: 'Malay', native: 'Bahasa Melayu', flag: '🇲🇾'),
  ForgeLanguage(code: 'ml', name: 'Malayalam', native: 'മലയാളം', flag: '🇮🇳'),
  ForgeLanguage(code: 'mt', name: 'Maltese', native: 'Malti', flag: '🇲🇹'),
  ForgeLanguage(code: 'mi', name: 'Maori', native: 'Te Reo Māori', flag: '🇳🇿'),
  ForgeLanguage(code: 'mr', name: 'Marathi', native: 'मराठी', flag: '🇮🇳'),
  ForgeLanguage(code: 'mn', name: 'Mongolian', native: 'Монгол', flag: '🇲🇳'),
  ForgeLanguage(code: 'my', name: 'Myanmar (Burmese)', native: 'မြန်မာဘာသာ', flag: '🇲🇲'),
  ForgeLanguage(code: 'ne', name: 'Nepali', native: 'नेपाली', flag: '🇳🇵'),
  ForgeLanguage(code: 'no', name: 'Norwegian', native: 'Norsk', flag: '🇳🇴'),
  ForgeLanguage(code: 'or', name: 'Odia (Oriya)', native: 'ଓଡ଼ିଆ', flag: '🇮🇳'),
  ForgeLanguage(code: 'ps', name: 'Pashto', native: 'پښتو', flag: '🇦🇫'),
  ForgeLanguage(code: 'fa', name: 'Persian', native: 'فارسی', flag: '🇮🇷'),
  ForgeLanguage(code: 'pl', name: 'Polish', native: 'Polski', flag: '🇵🇱'),
  ForgeLanguage(code: 'pt', name: 'Portuguese', native: 'Português', flag: '🇵🇹'),
  ForgeLanguage(code: 'pa', name: 'Punjabi', native: 'ਪੰਜਾਬੀ', flag: '🇮🇳'),
  ForgeLanguage(code: 'ro', name: 'Romanian', native: 'Română', flag: '🇷🇴'),
  ForgeLanguage(code: 'ru', name: 'Russian', native: 'Русский', flag: '🇷🇺'),
  ForgeLanguage(code: 'sm', name: 'Samoan', native: 'Gagana Samoa', flag: '🇼🇸'),
  ForgeLanguage(code: 'gd', name: 'Scots Gaelic', native: 'Gàidhlig', flag: '🏴󠁧󠁢󠁳󠁣󠁴󠁿'),
  ForgeLanguage(code: 'sr', name: 'Serbian', native: 'Српски', flag: '🇷🇸'),
  ForgeLanguage(code: 'st', name: 'Sesotho', native: 'Sesotho', flag: '🇱🇸'),
  ForgeLanguage(code: 'sn', name: 'Shona', native: 'chiShona', flag: '🇿🇼'),
  ForgeLanguage(code: 'sd', name: 'Sindhi', native: 'سنڌي', flag: '🇵🇰'),
  ForgeLanguage(code: 'si', name: 'Sinhala', native: 'සිංහල', flag: '🇱🇰'),
  ForgeLanguage(code: 'sk', name: 'Slovak', native: 'Slovenčina', flag: '🇸🇰'),
  ForgeLanguage(code: 'sl', name: 'Slovenian', native: 'Slovenščina', flag: '🇸🇮'),
  ForgeLanguage(code: 'so', name: 'Somali', native: 'Soomaali', flag: '🇸🇴'),
  ForgeLanguage(code: 'es', name: 'Spanish', native: 'Español', flag: '🇪🇸'),
  ForgeLanguage(code: 'su', name: 'Sundanese', native: 'Basa Sunda', flag: '🇮🇩'),
  ForgeLanguage(code: 'sw', name: 'Swahili', native: 'Kiswahili', flag: '🇰🇪'),
  ForgeLanguage(code: 'sv', name: 'Swedish', native: 'Svenska', flag: '🇸🇪'),
  ForgeLanguage(code: 'tg', name: 'Tajik', native: 'Тоҷикӣ', flag: '🇹🇯'),
  ForgeLanguage(code: 'ta', name: 'Tamil', native: 'தமிழ்', flag: '🇮🇳'),
  ForgeLanguage(code: 'tt', name: 'Tatar', native: 'Татар теле', flag: '🇷🇺'),
  ForgeLanguage(code: 'te', name: 'Telugu', native: 'తెలుగు', flag: '🇮🇳'),
  ForgeLanguage(code: 'th', name: 'Thai', native: 'ภาษาไทย', flag: '🇹🇭'),
  ForgeLanguage(code: 'tr', name: 'Turkish', native: 'Türkçe', flag: '🇹🇷'),
  ForgeLanguage(code: 'tk', name: 'Turkmen', native: 'Türkmen', flag: '🇹🇲'),
  ForgeLanguage(code: 'uk', name: 'Ukrainian', native: 'Українська', flag: '🇺🇦'),
  ForgeLanguage(code: 'ur', name: 'Urdu', native: 'اردو', flag: '🇵🇰'),
  ForgeLanguage(code: 'ug', name: 'Uyghur', native: 'ئۇيغۇرچە', flag: '🇨🇳'),
  ForgeLanguage(code: 'uz', name: 'Uzbek', native: "O'zbek", flag: '🇺🇿'),
  ForgeLanguage(code: 'vi', name: 'Vietnamese', native: 'Tiếng Việt', flag: '🇻🇳'),
  ForgeLanguage(code: 'cy', name: 'Welsh', native: 'Cymraeg', flag: '🏴󠁧󠁢󠁷󠁬󠁳󠁿'),
  ForgeLanguage(code: 'xh', name: 'Xhosa', native: 'isiXhosa', flag: '🇿🇦'),
  ForgeLanguage(code: 'yi', name: 'Yiddish', native: 'ייִדיש', flag: '🇮🇱'),
  ForgeLanguage(code: 'yo', name: 'Yoruba', native: 'Yorùbá', flag: '🇳🇬'),
  ForgeLanguage(code: 'zu', name: 'Zulu', native: 'isiZulu', flag: '🇿🇦'),
];

// ── Language Provider ─────────────────────────────────────────────────────────

class LanguageNotifier extends Notifier<ForgeLanguage> {
  static const _prefKey = 'forge_app_language_code';

  @override
  ForgeLanguage build() {
    _load();
    return kAllLanguages.first; // English default
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final code = prefs.getString(_prefKey);
    if (code != null) {
      final lang = kAllLanguages.where((l) => l.code == code).firstOrNull;
      if (lang != null) state = lang;
    }
  }

  Future<void> setLanguage(ForgeLanguage lang) async {
    state = lang;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefKey, lang.code);
  }
}

final languageProvider = NotifierProvider<LanguageNotifier, ForgeLanguage>(
  LanguageNotifier.new,
);

// ── Auto-Translate Toggle Provider ───────────────────────────────────────────

class AutoTranslateNotifier extends Notifier<bool> {
  static const _prefKey = 'forge_chat_auto_translate';

  @override
  bool build() {
    _load();
    return false;
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    state = prefs.getBool(_prefKey) ?? false;
  }

  Future<void> toggle() async {
    state = !state;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefKey, state);
  }

  Future<void> set(bool val) async {
    state = val;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefKey, val);
  }
}

final autoTranslateProvider = NotifierProvider<AutoTranslateNotifier, bool>(
  AutoTranslateNotifier.new,
);
