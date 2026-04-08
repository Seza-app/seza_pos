import 'package:seza_pos/seza_ai/ai_language.dart';
import 'package:seza_pos/seza_ai/merchant_summary.dart';

enum MerchantChatRole { user, assistant }

class MerchantChatMessage {
  final MerchantChatRole role;
  final String text;
  final DateTime createdAt;

  const MerchantChatMessage({
    required this.role,
    required this.text,
    required this.createdAt,
  });

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'role': role.name,
      'text': text,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory MerchantChatMessage.fromJson(Map<String, dynamic> raw) {
    final roleName = (raw['role'] ?? '').toString().trim();
    final role = roleName == MerchantChatRole.user.name
        ? MerchantChatRole.user
        : MerchantChatRole.assistant;
    final createdAt =
        DateTime.tryParse(
          (raw['createdAt'] ?? '').toString().trim(),
        )?.toLocal() ??
        DateTime.now();
    return MerchantChatMessage(
      role: role,
      text: (raw['text'] ?? '').toString().trim(),
      createdAt: createdAt,
    );
  }
}

class MerchantChatReply {
  final String source;
  final String answer;
  final List<String> followUps;
  final DateTime generatedAt;
  final String? model;
  final SezaAiLanguage language;

  const MerchantChatReply({
    required this.source,
    required this.answer,
    required this.followUps,
    required this.generatedAt,
    required this.language,
    this.model,
  });

  bool get isAiGenerated => source == 'proxy' || source == 'openai';

  factory MerchantChatReply.fromJson(
    Map<String, dynamic> raw, {
    required String source,
    String? model,
    SezaAiLanguage? fallbackLanguage,
  }) {
    List<String> readList(dynamic value) {
      if (value is! List) return const <String>[];
      return value
          .map((item) => item.toString().trim())
          .where((item) => item.isNotEmpty)
          .toList(growable: false);
    }

    final generatedAt =
        DateTime.tryParse(
          (raw['generatedAt'] ?? '').toString().trim(),
        )?.toLocal() ??
        DateTime.now();
    final rawModel = (raw['model'] ?? model ?? '').toString().trim();
    final rawLanguage = (raw['language'] ?? '').toString().trim();

    return MerchantChatReply(
      source: source,
      answer: (raw['answer'] ?? '').toString().trim(),
      followUps: readList(raw['followUps']),
      generatedAt: generatedAt,
      model: rawModel.isEmpty || rawModel.toLowerCase() == 'null'
          ? null
          : rawModel,
      language: rawLanguage.isEmpty
          ? (fallbackLanguage ?? SezaAiLanguage.sezaSupportDefault(null))
          : SezaAiLanguage.sezaSupportPreferenceOrDefault(rawLanguage),
    );
  }

  factory MerchantChatReply.localFallback({
    required MerchantSummarySnapshot snapshot,
    required String question,
    SezaAiLanguage? preferredLanguage,
  }) {
    final helper = _LocalMerchantChatHelper(
      snapshot: snapshot,
      question: question,
      preferredLanguage: preferredLanguage,
    );
    return MerchantChatReply(
      source: 'local',
      answer: helper.answer(),
      followUps: helper.followUps(),
      generatedAt: DateTime.now(),
      model: null,
      language: helper.language,
    );
  }
}

class _LocalMerchantChatHelper {
  final MerchantSummarySnapshot snapshot;
  final String question;
  final SezaAiLanguage? preferredLanguage;

  _LocalMerchantChatHelper({
    required this.snapshot,
    required this.question,
    this.preferredLanguage,
  });

  late final String _lower = question.trim().toLowerCase();
  late final SezaAiLanguage _language = _detectLanguage();

  SezaAiLanguage get language => _language;

  MerchantDailySnapshot? get _today =>
      snapshot.last7Days.isEmpty ? null : snapshot.last7Days.last;

  MerchantDailySnapshot? get _yesterday => snapshot.last7Days.length < 2
      ? null
      : snapshot.last7Days[snapshot.last7Days.length - 2];

  MerchantBreakdownItem? get _bestCategory =>
      snapshot.topCategories.isEmpty ? null : snapshot.topCategories.first;

  MerchantBreakdownItem? get _bestProduct =>
      snapshot.topProducts.isEmpty ? null : snapshot.topProducts.first;

  List<MapEntry<String, int>> get _paymentMix {
    final items = snapshot.paymentMethodCounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return items;
  }

  String answer() {
    if (snapshot.totalOrders <= 0) {
      return _text(
        en: 'I need completed POS sales before I can answer merchant questions well.',
        fr: 'J’ai besoin de ventes POS finalisées avant de pouvoir répondre correctement.',
        ht: 'Mwen bezwen kèk lavant POS fini avan mwen ka reponn kestyon yo byen.',
      );
    }

    if (_asksProfit()) {
      return _text(
        en: 'I can estimate sales, orders, and top products, but I cannot calculate real profit yet because purchase cost and expense data are missing.',
        fr: 'Je peux estimer les ventes, les commandes et les meilleurs produits, mais pas le vrai profit pour l’instant car les coûts d’achat et dépenses ne sont pas disponibles.',
        ht: 'Mwen ka estime lavant, kantite kòmand ak pi bon pwodwi yo, men mwen pa ka kalkile pwofi reyèl la san pri acha ak depans yo.',
      );
    }

    if (_asksToday()) {
      final today = _today;
      final revenue = formatMoney(today?.revenue ?? 0);
      final orders = today?.orders ?? 0;
      return _text(
        en: 'Today you sold $revenue across $orders orders.${_bestCategory == null ? '' : ' ${_bestCategory!.name} remains your strongest category overall.'}',
        fr: 'Aujourd’hui, vous avez vendu $revenue sur $orders commandes.${_bestCategory == null ? '' : ' ${_bestCategory!.name} reste votre catégorie la plus forte.'}',
        ht: 'Jodi a ou vann $revenue sou $orders kòmand.${_bestCategory == null ? '' : ' ${_bestCategory!.name} rete kategori ki pi fò ou a.'}',
      );
    }

    if (_asksYesterday()) {
      final yesterday = _yesterday;
      if (yesterday == null) {
        return _text(
          en: 'I do not have enough history to answer for yesterday yet.',
          fr: 'Je n’ai pas encore assez d’historique pour répondre sur hier.',
          ht: 'Mwen poko gen ase istwa pou reponn pou yè.',
        );
      }
      return _text(
        en: 'Yesterday you sold ${formatMoney(yesterday.revenue)} across ${yesterday.orders} orders.',
        fr: 'Hier, vous avez vendu ${formatMoney(yesterday.revenue)} sur ${yesterday.orders} commandes.',
        ht: 'Yè ou vann ${formatMoney(yesterday.revenue)} sou ${yesterday.orders} kòmand.',
      );
    }

    if (_asksThisWeek()) {
      final weekRevenue = snapshot.last7Days.fold<double>(
        0,
        (sum, day) => sum + day.revenue,
      );
      final weekOrders = snapshot.last7Days.fold<int>(
        0,
        (sum, day) => sum + day.orders,
      );
      final peak = _peakDay();
      return _text(
        en: 'In the last 7 days you sold ${formatMoney(weekRevenue)} across $weekOrders orders.${peak == null ? '' : ' Your strongest day was ${peak.date} with ${formatMoney(peak.revenue)}.'}',
        fr: 'Sur les 7 derniers jours, vous avez vendu ${formatMoney(weekRevenue)} sur $weekOrders commandes.${peak == null ? '' : ' Votre meilleure journée a été ${peak.date} avec ${formatMoney(peak.revenue)}.'}',
        ht: 'Nan 7 dènye jou yo, ou vann ${formatMoney(weekRevenue)} sou $weekOrders kòmand.${peak == null ? '' : ' Pi bon jou a te ${peak.date} ak ${formatMoney(peak.revenue)}.'}',
      );
    }

    if (_asksOrders()) {
      return _text(
        en: 'You have ${snapshot.totalOrders} completed orders in this POS history.',
        fr: 'Vous avez ${snapshot.totalOrders} commandes finalisées dans cet historique POS.',
        ht: 'Ou gen ${snapshot.totalOrders} kòmand ki fini nan istwa POS sa a.',
      );
    }

    if (_asksAverageTicket()) {
      return _text(
        en: 'Your average ticket is ${formatMoney(snapshot.averageTicket)}.',
        fr: 'Votre panier moyen est de ${formatMoney(snapshot.averageTicket)}.',
        ht: 'Tikè mwayen ou se ${formatMoney(snapshot.averageTicket)}.',
      );
    }

    if (_asksBestProduct()) {
      final bestProduct = _bestProduct;
      if (bestProduct == null) {
        return _text(
          en: 'I need more sales history before I can rank products.',
          fr: 'J’ai besoin de plus d’historique avant de classer les produits.',
          ht: 'Mwen bezwen plis istwa lavant anvan mwen ka klase pwodwi yo.',
        );
      }
      return _text(
        en: '${bestProduct.name} is your top product with ${bestProduct.quantity} units sold and ${formatMoney(bestProduct.revenue)} in revenue.',
        fr: '${bestProduct.name} est votre meilleur produit avec ${bestProduct.quantity} unités vendues et ${formatMoney(bestProduct.revenue)} de revenus.',
        ht: '${bestProduct.name} se pi bon pwodwi ou a ak ${bestProduct.quantity} inite vann ak ${formatMoney(bestProduct.revenue)} nan revni.',
      );
    }

    if (_asksCategory()) {
      final bestCategory = _bestCategory;
      if (bestCategory == null) {
        return _text(
          en: 'I need more sales history before I can rank categories.',
          fr: 'J’ai besoin de plus d’historique avant de classer les catégories.',
          ht: 'Mwen bezwen plis istwa lavant anvan mwen ka klase kategori yo.',
        );
      }
      return _text(
        en: '${bestCategory.name} is your strongest category with ${bestCategory.quantity} items sold and ${formatMoney(bestCategory.revenue)} in revenue.',
        fr: '${bestCategory.name} est votre catégorie la plus forte avec ${bestCategory.quantity} articles vendus et ${formatMoney(bestCategory.revenue)} de revenus.',
        ht: '${bestCategory.name} se kategori ki pi fò ou a ak ${bestCategory.quantity} atik vann ak ${formatMoney(bestCategory.revenue)} nan revni.',
      );
    }

    if (_asksRestock()) {
      final bestProduct = _bestProduct;
      if (bestProduct == null) {
        return _text(
          en: 'I need more sales history before I can suggest what to restock.',
          fr: 'J’ai besoin de plus d’historique avant de suggérer le réapprovisionnement.',
          ht: 'Mwen bezwen plis istwa lavant anvan mwen ka di w kisa pou restoke.',
        );
      }
      final second = snapshot.topProducts.length > 1
          ? snapshot.topProducts[1]
          : null;
      return _text(
        en: second == null
            ? 'Restock ${bestProduct.name} first. It sold ${bestProduct.quantity} units and generated ${formatMoney(bestProduct.revenue)}.'
            : 'Restock ${bestProduct.name} first, then watch ${second.name}. They are your two strongest products by sales.',
        fr: second == null
            ? 'Réapprovisionnez ${bestProduct.name} d’abord. Ce produit a vendu ${bestProduct.quantity} unités et généré ${formatMoney(bestProduct.revenue)}.'
            : 'Réapprovisionnez ${bestProduct.name} d’abord, puis surveillez ${second.name}. Ce sont vos deux produits les plus forts.',
        ht: second == null
            ? 'Restoke ${bestProduct.name} an premye. Li vann ${bestProduct.quantity} inite epi li pote ${formatMoney(bestProduct.revenue)}.'
            : 'Restoke ${bestProduct.name} an premye, apre sa siveye ${second.name}. Se de pwodwi ki pi fò yo.',
      );
    }

    if (_asksPayments()) {
      if (_paymentMix.isEmpty) {
        return _text(
          en: 'I need more completed orders before I can explain your payment mix.',
          fr: 'J’ai besoin de plus de commandes finalisées avant d’expliquer votre mix de paiement.',
          ht: 'Mwen bezwen plis kòmand ki fini anvan mwen ka esplike melanj peman ou yo.',
        );
      }
      final top = _paymentMix.first;
      final details = _paymentMix
          .take(3)
          .map((entry) => '${entry.key}: ${entry.value}')
          .join(', ');
      return _text(
        en: '${top.key} is your busiest payment method. Current mix: $details.',
        fr: '${top.key} est votre mode de paiement le plus utilisé. Mix actuel : $details.',
        ht: '${top.key} se metòd peman ki pi itilize a. Melanj aktyèl la: $details.',
      );
    }

    if (_asksTrend()) {
      final peak = _peakDay();
      final slow = _slowDay();
      return _text(
        en: 'Your last 7 days produced ${formatMoney(snapshot.last7Days.fold<double>(0, (sum, day) => sum + day.revenue))}.${peak == null ? '' : ' Best day: ${peak.date} at ${formatMoney(peak.revenue)}.'}${slow == null ? '' : ' Slowest day: ${slow.date} at ${formatMoney(slow.revenue)}.'}',
        fr: 'Vos 7 derniers jours ont généré ${formatMoney(snapshot.last7Days.fold<double>(0, (sum, day) => sum + day.revenue))}.${peak == null ? '' : ' Meilleure journée : ${peak.date} avec ${formatMoney(peak.revenue)}.'}${slow == null ? '' : ' Journée la plus faible : ${slow.date} avec ${formatMoney(slow.revenue)}.'}',
        ht: '7 dènye jou yo pote ${formatMoney(snapshot.last7Days.fold<double>(0, (sum, day) => sum + day.revenue))}.${peak == null ? '' : ' Pi bon jou a: ${peak.date} ak ${formatMoney(peak.revenue)}.'}${slow == null ? '' : ' Jou ki pi fèb la: ${slow.date} ak ${formatMoney(slow.revenue)}.'}',
      );
    }

    return _text(
      en: '${snapshot.merchantName} has ${snapshot.totalOrders} orders, ${formatMoney(snapshot.totalRevenue)} in total sales, and an average ticket of ${formatMoney(snapshot.averageTicket)}.${_bestProduct == null ? '' : ' Your top product is ${_bestProduct!.name}.'}',
      fr: '${snapshot.merchantName} a ${snapshot.totalOrders} commandes, ${formatMoney(snapshot.totalRevenue)} de ventes totales et un panier moyen de ${formatMoney(snapshot.averageTicket)}.${_bestProduct == null ? '' : ' Votre meilleur produit est ${_bestProduct!.name}.'}',
      ht: '${snapshot.merchantName} gen ${snapshot.totalOrders} kòmand, ${formatMoney(snapshot.totalRevenue)} nan lavant total, epi tikè mwayen an se ${formatMoney(snapshot.averageTicket)}.${_bestProduct == null ? '' : ' Pi bon pwodwi ou a se ${_bestProduct!.name}.'}',
    );
  }

  List<String> followUps() {
    return switch (_language) {
      SezaAiLanguage.fr => const <String>[
        'Combien j’ai vendu aujourd’hui ?',
        'Quel produit faut-il réapprovisionner ?',
        'Quelle catégorie est la plus forte ?',
      ],
      SezaAiLanguage.ht => const <String>[
        'Konbyen mwen vann jodi a?',
        'Ki pwodwi mwen dwe restoke?',
        'Ki kategori ki pi fò?',
      ],
      SezaAiLanguage.en => const <String>[
        'How much did I sell today?',
        'What should I restock next?',
        'Which category is strongest?',
      ],
    };
  }

  MerchantDailySnapshot? _peakDay() {
    if (snapshot.last7Days.isEmpty) return null;
    MerchantDailySnapshot? peak;
    for (final day in snapshot.last7Days) {
      if (peak == null || day.revenue > peak.revenue) peak = day;
    }
    return peak;
  }

  MerchantDailySnapshot? _slowDay() {
    if (snapshot.last7Days.isEmpty) return null;
    MerchantDailySnapshot? slow;
    for (final day in snapshot.last7Days) {
      if (slow == null || day.revenue < slow.revenue) slow = day;
    }
    return slow;
  }

  bool _asksToday() =>
      _hasAny(const <String>['today', 'jodi', 'aujourd', 'aujourdhui']);

  bool _asksYesterday() =>
      _hasAny(const <String>['yesterday', 'hier', 'ye ', 'yè']);

  bool _asksThisWeek() => _hasAny(const <String>[
    'this week',
    'week',
    'semaine',
    'semenn',
    'semen',
  ]);

  bool _asksOrders() => _hasAny(const <String>[
    'how many orders',
    'orders',
    'commandes',
    'kòmand',
    'komand',
  ]);

  bool _asksAverageTicket() => _hasAny(const <String>[
    'average ticket',
    'avg ticket',
    'panier moyen',
    'ticket moyen',
    'mwayen',
  ]);

  bool _asksBestProduct() => _hasAny(const <String>[
    'top product',
    'best product',
    'best seller',
    'product',
    'produit',
    'pwodwi',
  ]);

  bool _asksCategory() => _hasAny(const <String>[
    'category',
    'catégorie',
    'categorie',
    'kategori',
    'strongest',
  ]);

  bool _asksRestock() => _hasAny(const <String>[
    'restock',
    'stock',
    'inventory',
    'réappro',
    'reappro',
    'restoke',
  ]);

  bool _asksPayments() => _hasAny(const <String>[
    'payment',
    'cash',
    'card',
    'mobile',
    'paiement',
    'carte',
    'cash',
    'kat',
    'peman',
  ]);

  bool _asksTrend() => _hasAny(const <String>[
    'trend',
    'best day',
    'slow day',
    'performance',
    'tendance',
    'jou',
    'peak',
  ]);

  bool _asksProfit() =>
      _hasAny(const <String>['profit', 'margin', 'marge', 'pwofi']);

  bool _hasAny(List<String> needles) {
    for (final needle in needles) {
      if (_lower.contains(needle)) return true;
    }
    return false;
  }

  SezaAiLanguage _detectLanguage() {
    if (preferredLanguage != null) return preferredLanguage!;
    if (_hasAny(const <String>[
      'konbyen',
      'jodi',
      'restoke',
      'kategori',
      'pwodwi',
      'peman',
      'kòmand',
      'komand',
      'pwofi',
      'vann',
    ])) {
      return SezaAiLanguage.ht;
    }
    if (_hasAny(const <String>[
      'combien',
      'aujourd',
      'hier',
      'catégorie',
      'categorie',
      'produit',
      'paiement',
      'commande',
      'profit',
      'vente',
      'réappro',
      'reappro',
    ])) {
      return SezaAiLanguage.fr;
    }
    return preferredLanguage ?? SezaAiLanguage.en;
  }

  String _text({required String en, required String fr, required String ht}) {
    return switch (_language) {
      SezaAiLanguage.en => en,
      SezaAiLanguage.fr => fr,
      SezaAiLanguage.ht => ht,
    };
  }

  String formatMoney(double amount) {
    final normalized = amount.toStringAsFixed(2);
    if (snapshot.currency.trim().toUpperCase() == 'USD') {
      return '\$$normalized';
    }
    return '$normalized ${snapshot.currency.trim().toUpperCase()}';
  }
}
