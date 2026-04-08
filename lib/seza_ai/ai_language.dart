enum SezaAiLanguage {
  en,
  fr,
  ht;

  static const List<SezaAiLanguage> sezaSupportOrder = <SezaAiLanguage>[
    SezaAiLanguage.ht,
    SezaAiLanguage.fr,
    SezaAiLanguage.en,
  ];

  static SezaAiLanguage fromLanguageCode(String? code) {
    final normalized = (code ?? '')
        .trim()
        .toLowerCase()
        .replaceAll('_', '-')
        .split('-')
        .first;
    switch (normalized) {
      case 'fr':
        return SezaAiLanguage.fr;
      case 'ht':
        return SezaAiLanguage.ht;
      default:
        return SezaAiLanguage.en;
    }
  }

  static SezaAiLanguage sezaSupportDefault(String? code) {
    final normalized = (code ?? '')
        .trim()
        .toLowerCase()
        .replaceAll('_', '-')
        .split('-')
        .first;
    switch (normalized) {
      case 'fr':
        return SezaAiLanguage.fr;
      case 'ht':
        return SezaAiLanguage.ht;
      default:
        return SezaAiLanguage.ht;
    }
  }

  static SezaAiLanguage sezaSupportPreferenceOrDefault(String? code) {
    final normalized = (code ?? '')
        .trim()
        .toLowerCase()
        .replaceAll('_', '-')
        .split('-')
        .first;
    switch (normalized) {
      case 'en':
        return SezaAiLanguage.en;
      case 'fr':
        return SezaAiLanguage.fr;
      case 'ht':
        return SezaAiLanguage.ht;
      default:
        return sezaSupportDefault(null);
    }
  }

  String get code => name;

  String get label {
    switch (this) {
      case SezaAiLanguage.fr:
        return 'Francais';
      case SezaAiLanguage.ht:
        return 'Kreyol';
      case SezaAiLanguage.en:
        return 'English';
    }
  }

  String get shortLabel {
    switch (this) {
      case SezaAiLanguage.fr:
        return 'FR';
      case SezaAiLanguage.ht:
        return 'HT';
      case SezaAiLanguage.en:
        return 'EN';
    }
  }
}
