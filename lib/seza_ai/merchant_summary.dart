import 'package:seza_pos/seza_ai/ai_language.dart';

class MerchantBreakdownItem {
  final String name;
  final int quantity;
  final double revenue;

  const MerchantBreakdownItem({
    required this.name,
    required this.quantity,
    required this.revenue,
  });

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'name': name,
      'quantity': quantity,
      'revenue': revenue,
    };
  }
}

class MerchantDailySnapshot {
  final String date;
  final int orders;
  final double revenue;

  const MerchantDailySnapshot({
    required this.date,
    required this.orders,
    required this.revenue,
  });

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'date': date,
      'orders': orders,
      'revenue': revenue,
    };
  }
}

class MerchantSummarySnapshot {
  final String merchantId;
  final String merchantName;
  final String businessCategory;
  final String currency;
  final int totalOrders;
  final int totalItems;
  final double totalRevenue;
  final double averageTicket;
  final Map<String, int> paymentMethodCounts;
  final List<MerchantBreakdownItem> topCategories;
  final List<MerchantBreakdownItem> topProducts;
  final List<MerchantDailySnapshot> last7Days;
  final DateTime generatedAt;

  const MerchantSummarySnapshot({
    required this.merchantId,
    required this.merchantName,
    required this.businessCategory,
    required this.currency,
    required this.totalOrders,
    required this.totalItems,
    required this.totalRevenue,
    required this.averageTicket,
    required this.paymentMethodCounts,
    required this.topCategories,
    required this.topProducts,
    required this.last7Days,
    required this.generatedAt,
  });

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'merchantId': merchantId,
      'merchantName': merchantName,
      'businessCategory': businessCategory,
      'currency': currency,
      'totalOrders': totalOrders,
      'totalItems': totalItems,
      'totalRevenue': totalRevenue,
      'averageTicket': averageTicket,
      'paymentMethodCounts': paymentMethodCounts,
      'topCategories': topCategories.map((item) => item.toJson()).toList(),
      'topProducts': topProducts.map((item) => item.toJson()).toList(),
      'last7Days': last7Days.map((day) => day.toJson()).toList(),
      'generatedAt': generatedAt.toIso8601String(),
    };
  }
}

class MerchantSummary {
  final String source;
  final String headline;
  final String narrative;
  final String? topCategory;
  final List<String> takeaways;
  final List<String> restockSuggestions;
  final List<String> actionItems;
  final String? riskNote;
  final DateTime generatedAt;
  final String? model;

  const MerchantSummary({
    required this.source,
    required this.headline,
    required this.narrative,
    required this.topCategory,
    required this.takeaways,
    required this.restockSuggestions,
    required this.actionItems,
    required this.riskNote,
    required this.generatedAt,
    this.model,
  });

  bool get isAiGenerated => source == 'proxy' || source == 'openai';

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'source': source,
      'headline': headline,
      'narrative': narrative,
      'topCategory': topCategory,
      'takeaways': takeaways,
      'restockSuggestions': restockSuggestions,
      'actionItems': actionItems,
      'riskNote': riskNote,
      'generatedAt': generatedAt.toIso8601String(),
      'model': model,
    };
  }

  factory MerchantSummary.fromJson(
    Map<String, dynamic> raw, {
    required String source,
    String? model,
  }) {
    List<String> readStringList(dynamic value) {
      if (value is! List) return const <String>[];
      return value
          .map((item) => item.toString().trim())
          .where((item) => item.isNotEmpty)
          .toList(growable: false);
    }

    String? readOptionalString(dynamic value) {
      final text = (value ?? '').toString().trim();
      return text.isEmpty ? null : text;
    }

    final generatedRaw = (raw['generatedAt'] ?? '').toString().trim();
    final generatedAt =
        DateTime.tryParse(generatedRaw)?.toLocal() ?? DateTime.now();

    return MerchantSummary(
      source: source,
      headline: (raw['headline'] ?? 'Merchant overview').toString().trim(),
      narrative: (raw['narrative'] ?? '').toString().trim(),
      topCategory: readOptionalString(raw['topCategory']),
      takeaways: readStringList(raw['takeaways']),
      restockSuggestions: readStringList(raw['restockSuggestions']),
      actionItems: readStringList(raw['actionItems']),
      riskNote: readOptionalString(raw['riskNote']),
      generatedAt: generatedAt,
      model: readOptionalString(raw['model']) ?? model,
    );
  }

  factory MerchantSummary.localFallback(
    MerchantSummarySnapshot snapshot, {
    String? note,
    SezaAiLanguage preferredLanguage = SezaAiLanguage.ht,
  }) {
    String formatMoney(double amount) {
      final normalized = amount.toStringAsFixed(2);
      if (snapshot.currency.trim().toUpperCase() == 'USD') {
        return '\$$normalized';
      }
      return '$normalized ${snapshot.currency.trim().toUpperCase()}';
    }

    String text({required String en, required String fr, required String ht}) {
      switch (preferredLanguage) {
        case SezaAiLanguage.fr:
          return fr;
        case SezaAiLanguage.ht:
          return ht;
        case SezaAiLanguage.en:
          return en;
      }
    }

    final bestCategory = snapshot.topCategories.isEmpty
        ? null
        : snapshot.topCategories.first;
    final bestProduct = snapshot.topProducts.isEmpty
        ? null
        : snapshot.topProducts.first;
    final bestDay = snapshot.last7Days.fold<MerchantDailySnapshot?>(null, (
      best,
      day,
    ) {
      if (best == null || day.revenue > best.revenue) return day;
      return best;
    });

    final takeaways = <String>[
      text(
        en: '${snapshot.totalOrders} orders generated ${formatMoney(snapshot.totalRevenue)} total revenue.',
        fr: '${snapshot.totalOrders} commandes ont genere ${formatMoney(snapshot.totalRevenue)} de revenus totaux.',
        ht: '${snapshot.totalOrders} komand te pwodwi ${formatMoney(snapshot.totalRevenue)} nan revni total.',
      ),
      if (bestCategory != null)
        text(
          en: '${bestCategory.name} is the top category with ${bestCategory.quantity} items sold.',
          fr: '${bestCategory.name} est la categorie principale avec ${bestCategory.quantity} articles vendus.',
          ht: '${bestCategory.name} se kategori prensipal la ak ${bestCategory.quantity} atik vann.',
        ),
      if (snapshot.averageTicket > 0)
        text(
          en: 'Average ticket is ${formatMoney(snapshot.averageTicket)}.',
          fr: 'Le panier moyen est de ${formatMoney(snapshot.averageTicket)}.',
          ht: 'Tike mwayen an se ${formatMoney(snapshot.averageTicket)}.',
        ),
    ];

    final restock = <String>[
      if (bestProduct != null)
        text(
          en: 'Restock ${bestProduct.name}; it sold ${bestProduct.quantity} units.',
          fr: 'Reapprovisionnez ${bestProduct.name}; il a vendu ${bestProduct.quantity} unites.',
          ht: 'Restoke ${bestProduct.name}; li vann ${bestProduct.quantity} inite.',
        ),
      ...snapshot.topProducts
          .skip(1)
          .take(2)
          .map(
            (item) => text(
              en: 'Watch ${item.name}; it generated ${formatMoney(item.revenue)}.',
              fr: 'Surveillez ${item.name}; il a genere ${formatMoney(item.revenue)}.',
              ht: 'Siveye ${item.name}; li pwodwi ${formatMoney(item.revenue)}.',
            ),
          ),
    ];

    final actions = <String>[
      if (bestDay != null && bestDay.revenue > 0)
        text(
          en: 'Plan extra float and stock for the strongest day pattern around ${bestDay.date}.',
          fr: 'Prevoyez plus de float et de stock autour du schema fort du ${bestDay.date}.',
          ht: 'Planifye plis float ak stok pou jou ki pi solid la otou ${bestDay.date}.',
        ),
      if (snapshot.paymentMethodCounts.isNotEmpty)
        text(
          en: 'Track the busiest payment channel and keep that flow funded before peak hours.',
          fr: 'Suivez le canal de paiement le plus actif et gardez-le alimente avant les heures de pointe.',
          ht: 'Swiv chanèl peman ki pi okipe a epi kenbe li finanse avan lè ki pi cho yo.',
        ),
      if ((snapshot.businessCategory).trim().isNotEmpty)
        text(
          en: 'Review pricing and margin for your ${snapshot.businessCategory} best sellers.',
          fr: 'Revoyez le prix et la marge de vos meilleures ventes en ${snapshot.businessCategory}.',
          ht: 'Revize pri ak maj pou pi bon vandè ${snapshot.businessCategory} ou yo.',
        ),
    ];

    final narrativeParts = <String>[
      text(
        en: '${snapshot.merchantName} recorded ${snapshot.totalOrders} orders and ${formatMoney(snapshot.totalRevenue)} in sales.',
        fr: '${snapshot.merchantName} a enregistre ${snapshot.totalOrders} commandes et ${formatMoney(snapshot.totalRevenue)} de ventes.',
        ht: '${snapshot.merchantName} anrejistre ${snapshot.totalOrders} komand ak ${formatMoney(snapshot.totalRevenue)} nan lavant.',
      ),
      if (bestCategory != null)
        text(
          en: '${bestCategory.name} led the business mix this period.',
          fr: '${bestCategory.name} a mene le mix business sur cette periode.',
          ht: '${bestCategory.name} te mennen melanj biznis la nan peryod sa a.',
        ),
      if (note != null && note.trim().isNotEmpty) note.trim(),
    ];

    return MerchantSummary(
      source: 'local',
      headline: snapshot.totalOrders <= 0
          ? text(
              en: 'Complete a few sales to unlock AI insights.',
              fr: 'Completez quelques ventes pour debloquer les insights IA.',
              ht: 'Fini kek lavant pou debloke insight IA yo.',
            )
          : text(
              en: '${snapshot.merchantName} sold ${formatMoney(snapshot.totalRevenue)} across ${snapshot.totalOrders} orders.',
              fr: '${snapshot.merchantName} a vendu ${formatMoney(snapshot.totalRevenue)} sur ${snapshot.totalOrders} commandes.',
              ht: '${snapshot.merchantName} vann ${formatMoney(snapshot.totalRevenue)} sou ${snapshot.totalOrders} komand.',
            ),
      narrative: narrativeParts.join(' '),
      topCategory: bestCategory?.name,
      takeaways: takeaways.take(3).toList(growable: false),
      restockSuggestions: restock.take(3).toList(growable: false),
      actionItems: actions.take(3).toList(growable: false),
      riskNote: null,
      generatedAt: DateTime.now(),
      model: null,
    );
  }
}
