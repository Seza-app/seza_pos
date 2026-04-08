part of 'app_modules.dart';

class BoutikShopPosScreen extends StatefulWidget {
  final String resellerId;
  final String agentName;

  const BoutikShopPosScreen({
    super.key,
    required this.resellerId,
    required this.agentName,
  });

  @override
  State<BoutikShopPosScreen> createState() => _BoutikShopPosScreenState();
}

class _BoutikShopPosScreenState extends State<BoutikShopPosScreen> {
  static const String _apiBase = String.fromEnvironment(
    'API_BASE',
    defaultValue: String.fromEnvironment(
      'SEZA_API_BASE_URL',
      defaultValue: String.fromEnvironment(
        'SEZA_API_BASE',
        defaultValue: 'https://api.seza.cash',
      ),
    ),
  );
  static const String _catalogStorageKey = 'seza_boutik_catalog_v1';
  static const String _historyStorageKey = 'seza_boutik_history_v1';
  static const String _profileStorageKey = 'seza_boutik_profile_v1';
  static const String _aiChatStorageKey = 'seza_boutik_ai_chat_v1';
  static const String _aiSummaryStorageKey = 'seza_boutik_ai_summary_v1';
  static const Set<String> _stripeZeroDecimalCurrencies = <String>{
    'bif',
    'clp',
    'djf',
    'gnf',
    'jpy',
    'kmf',
    'krw',
    'mga',
    'pyg',
    'rwf',
    'ugx',
    'vnd',
    'vuv',
    'xaf',
    'xof',
    'xpf',
  };

  final List<_BoutikProduct> _catalog = <_BoutikProduct>[
    const _BoutikProduct(
      barcode: '7501000111204',
      name: 'Coca-Cola 500ml',
      category: 'Drink',
      unitPrice: 1.25,
    ),
    const _BoutikProduct(
      barcode: '7501000113550',
      name: 'Sprite 500ml',
      category: 'Drink',
      unitPrice: 1.25,
    ),
    const _BoutikProduct(
      barcode: '6111034001057',
      name: 'Spaghetti 1lb',
      category: 'Food',
      unitPrice: 0.95,
    ),
    const _BoutikProduct(
      barcode: '6111255540013',
      name: 'Cooking Oil 1L',
      category: 'Food',
      unitPrice: 3.75,
    ),
    const _BoutikProduct(
      barcode: '6111255541140',
      name: 'Rice 2lb',
      category: 'Food',
      unitPrice: 2.40,
    ),
    const _BoutikProduct(
      barcode: '6111255543328',
      name: 'Sugar 1lb',
      category: 'Food',
      unitPrice: 1.35,
    ),
    const _BoutikProduct(
      barcode: '6111255542918',
      name: 'Soap Bar',
      category: 'Care',
      unitPrice: 0.70,
    ),
    const _BoutikProduct(
      barcode: '6111255545513',
      name: 'Toothpaste',
      category: 'Care',
      unitPrice: 1.80,
    ),
  ];

  final List<_BoutikCartLine> _cart = <_BoutikCartLine>[];
  final List<_BoutikSaleRecord> _history = <_BoutikSaleRecord>[];
  final Map<String, _BoutikProduct> _catalogByBarcode =
      <String, _BoutikProduct>{};
  final Set<String> _imageLookupInFlight = <String>{};
  final List<int> _tabBackStack = <int>[];

  late final TextEditingController _salesSearchController;
  late final TextEditingController _manageSearchController;

  var _ticketCounter = 1200;
  var _selectedTabIndex = 0;
  var _salesCategory = 'All';
  var _ordersView = _BoutikOrdersView.orders;
  var _manageView = _BoutikManageView.products;
  var _selectedPaymentMethod = _BoutikPaymentMethod.cash;
  var _isCheckoutProcessing = false;
  String? _businessName;
  String? _businessCategory;
  double? _posFeePercent;
  var _adminRequireProfile = true;
  var _useCategoryPosFees = false;
  final Map<String, double> _categoryPosFeePercents = <String, double>{};
  final MerchantAiService _merchantAiService = MerchantAiService();

  MerchantSummary? _merchantSummary;
  var _merchantSummaryLoading = false;
  final List<MerchantChatMessage> _askSezaMessages = <MerchantChatMessage>[];
  List<String> _askSezaSuggestions = const <String>[];
  var _askSezaSending = false;
  late SezaAiLanguage _merchantAiLanguage;
  static const List<IconData> _xsezaQuickActionIcons = <IconData>[
    Icons.add_circle_rounded,
    Icons.search_rounded,
    Icons.summarize_rounded,
    Icons.analytics_rounded,
  ];

  @override
  void initState() {
    super.initState();
    _merchantAiLanguage = SezaAiLanguage.sezaSupportDefault(
      WidgetsBinding.instance.platformDispatcher.locale.languageCode,
    );
    _askSezaSuggestions = _defaultAskSezaSuggestionsFor(_merchantAiLanguage);
    _salesSearchController = TextEditingController();
    _manageSearchController = TextEditingController();
    _syncCatalogIndex();
    unawaited(_initializeLocalState());
  }

  @override
  void dispose() {
    _salesSearchController.dispose();
    _manageSearchController.dispose();
    _merchantAiService.dispose();
    super.dispose();
  }

  void _syncCatalogIndex() {
    _catalogByBarcode
      ..clear()
      ..addEntries(
        _catalog.map(
          (product) =>
              MapEntry<String, _BoutikProduct>(product.barcode, product),
        ),
      );
  }

  Uri _apiUri(String path, [Map<String, String>? query]) {
    final normalizedPath = path.startsWith('/') ? path : '/$path';
    final base = Uri.parse(_apiBase);
    return base.replace(
      path: normalizedPath,
      queryParameters: query == null || query.isEmpty ? null : query,
    );
  }

  Map<String, dynamic> _asJsonMap(dynamic raw) {
    if (raw is Map<String, dynamic>) return raw;
    if (raw is Map) {
      return raw.map((key, value) => MapEntry(key.toString(), value));
    }
    return <String, dynamic>{};
  }

  bool _asBool(dynamic raw, {bool fallback = false}) {
    if (raw is bool) return raw;
    if (raw is num) return raw != 0;
    if (raw is String) {
      final normalized = raw.trim().toLowerCase();
      if (normalized == '1' ||
          normalized == 'true' ||
          normalized == 'yes' ||
          normalized == 'on') {
        return true;
      }
      if (normalized == '0' ||
          normalized == 'false' ||
          normalized == 'no' ||
          normalized == 'off') {
        return false;
      }
    }
    return fallback;
  }

  double? _asDouble(dynamic raw) {
    if (raw is num) return raw.toDouble();
    if (raw is String) {
      return double.tryParse(raw.trim().replaceAll(',', '.'));
    }
    return null;
  }

  String _normalizeCategoryKey(String raw) {
    return raw
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  Set<String> _categoryAliases(String raw) {
    final aliases = <String>{};
    final whole = _normalizeCategoryKey(raw);
    if (whole.isNotEmpty) aliases.add(whole);
    for (final part in raw.split(RegExp(r'[\/|,;]+'))) {
      final key = _normalizeCategoryKey(part);
      if (key.isNotEmpty) aliases.add(key);
    }
    final group = _categoryFeeGroup(raw);
    if (group.isNotEmpty) aliases.add(group);
    return aliases;
  }

  String _categoryFeeGroup(String raw) {
    final key = _normalizeCategoryKey(raw);
    if (key.isEmpty) return '';
    if (key.contains('electronic') ||
        key.contains('electromenager') ||
        key.contains('phone') ||
        key.contains('accessor') ||
        key.contains('cyber') ||
        key.contains('hardware') ||
        key.contains('quincaillerie') ||
        key.contains('auto') ||
        key.contains('pyes')) {
      return 'electronics';
    }
    if (key.contains('pharmacy') ||
        key.contains('famasi') ||
        key.contains('medical')) {
      return 'pharmacy';
    }
    if (key.contains('restaurant') ||
        key.contains('manje') ||
        key.contains('fritay') ||
        key.contains('bakery') ||
        key.contains('boulangerie')) {
      return 'restaurant';
    }
    if (key.contains('market') ||
        key.contains('episri') ||
        key.contains('grocery') ||
        key.contains('supermarket')) {
      return 'grocery';
    }
    if (key.contains('beauty') ||
        key.contains('cosmetic') ||
        key.contains('fashion') ||
        key.contains('shoe')) {
      return 'beauty';
    }
    return '';
  }

  Map<String, double> _parseCategoryFeeMap(dynamic raw) {
    final out = <String, double>{};
    if (raw is! List) return out;
    for (final entry in raw) {
      if (entry is! Map) continue;
      final item = entry.map((key, value) => MapEntry(key.toString(), value));
      final enabled = _asBool(
        item['is_enabled'] ?? item['isEnabled'],
        fallback: true,
      );
      if (!enabled) continue;
      final category = (item['category'] ?? '').toString().trim();
      final fee = _asDouble(item['fee_percent'] ?? item['feePercent']);
      if (category.isEmpty || fee == null) continue;
      final normalizedFee = fee.clamp(0, 100).toDouble();
      for (final alias in _categoryAliases(category)) {
        out[alias] = normalizedFee;
      }
    }
    return out;
  }

  Future<Map<String, dynamic>> _readJson(http.Response response) async {
    if (response.body.trim().isEmpty) return <String, dynamic>{};
    try {
      final decoded = jsonDecode(response.body);
      return _asJsonMap(decoded);
    } catch (_) {
      return <String, dynamic>{};
    }
  }

  Future<void> _loadProfileFromApi() async {
    try {
      final uri = _apiUri('/api/boutik/profile', <String, String>{
        'resellerId': widget.resellerId,
      });
      final response = await http.get(uri).timeout(const Duration(seconds: 12));
      if (response.statusCode != 200) return;
      final payload = await _readJson(response);
      final profileRaw = _asJsonMap(payload['profile']);
      if (!mounted || profileRaw.isEmpty) return;

      final businessName =
          (profileRaw['business_name'] ?? profileRaw['businessName'] ?? '')
              .toString()
              .trim();
      final businessCategory =
          (profileRaw['business_category'] ??
                  profileRaw['businessCategory'] ??
                  '')
              .toString()
              .trim();
      final posFee = _asDouble(
        profileRaw['pos_fee_percent'] ?? profileRaw['posFeePercent'],
      );
      final requireProfile = _asBool(
        profileRaw['require_profile'] ?? profileRaw['requireProfile'],
        fallback: true,
      );
      final useCategoryFees = _asBool(
        profileRaw['use_category_fees'] ?? profileRaw['useCategoryFees'],
        fallback: false,
      );
      final categoryFeeMap = _parseCategoryFeeMap(
        payload['categoryFees'] ?? payload['category_fees'],
      );

      setState(() {
        if (businessName.isNotEmpty) _businessName = businessName;
        if (businessCategory.isNotEmpty) _businessCategory = businessCategory;
        if (posFee != null) _posFeePercent = posFee;
        _adminRequireProfile = requireProfile;
        _useCategoryPosFees = useCategoryFees;
        _categoryPosFeePercents
          ..clear()
          ..addAll(categoryFeeMap);
      });

      await _persistProfileToLocal();
      if (businessCategory.isNotEmpty) {
        await _seedCatalogForCategory(businessCategory, silent: true);
      }
    } catch (_) {}
  }

  Future<void> _syncProfileToApi() async {
    final businessName = (_businessName ?? '').trim();
    final businessCategory = (_businessCategory ?? '').trim();
    if (businessName.isEmpty || businessCategory.isEmpty) return;
    try {
      final uri = _apiUri('/api/boutik/profile');
      final response = await http
          .post(
            uri,
            headers: const <String, String>{'Content-Type': 'application/json'},
            body: jsonEncode(<String, dynamic>{
              'resellerId': widget.resellerId,
              'businessName': businessName,
              'businessCategory': businessCategory,
            }),
          )
          .timeout(const Duration(seconds: 12));
      if (response.statusCode != 200) return;
      final payload = await _readJson(response);
      final profileRaw = _asJsonMap(payload['profile']);
      final posFee = _asDouble(
        profileRaw['pos_fee_percent'] ?? profileRaw['posFeePercent'],
      );
      final requireProfile = _asBool(
        profileRaw['require_profile'] ?? profileRaw['requireProfile'],
        fallback: _adminRequireProfile,
      );
      final useCategoryFees = _asBool(
        profileRaw['use_category_fees'] ?? profileRaw['useCategoryFees'],
        fallback: _useCategoryPosFees,
      );
      final categoryFeeMap = _parseCategoryFeeMap(
        payload['categoryFees'] ?? payload['category_fees'],
      );

      if (!mounted) return;
      setState(() {
        if (posFee != null) _posFeePercent = posFee;
        _adminRequireProfile = requireProfile;
        _useCategoryPosFees = useCategoryFees;
        if (categoryFeeMap.isNotEmpty) {
          _categoryPosFeePercents
            ..clear()
            ..addAll(categoryFeeMap);
        }
      });
      await _persistProfileToLocal();
    } catch (_) {}
  }

  Future<void> _loadCategoryFeesFromApi() async {
    try {
      final uri = _apiUri('/api/boutik/category-fees', <String, String>{
        'resellerId': widget.resellerId,
        'includeDisabled': '1',
        'limit': '500',
      });
      final response = await http.get(uri).timeout(const Duration(seconds: 12));
      if (response.statusCode != 200) return;
      final payload = await _readJson(response);
      final categoryFeeMap = _parseCategoryFeeMap(
        payload['categoryFees'] ?? payload['category_fees'],
      );
      if (!mounted) return;
      setState(() {
        _categoryPosFeePercents
          ..clear()
          ..addAll(categoryFeeMap);
      });
      await _persistProfileToLocal();
    } catch (_) {}
  }

  Future<void> _loadCatalogFromApi() async {
    try {
      final uri = _apiUri('/api/boutik/products', <String, String>{
        'resellerId': widget.resellerId,
        'limit': '1000',
      });
      final response = await http.get(uri).timeout(const Duration(seconds: 15));
      if (response.statusCode != 200) return;
      final payload = await _readJson(response);
      final productsRaw = payload['products'];
      if (productsRaw is! List) return;

      final loaded = <_BoutikProduct>[];
      for (final entry in productsRaw) {
        if (entry is! Map) continue;
        final mappedEntry = entry.map(
          (key, value) => MapEntry(key.toString(), value),
        );
        final mapped = <String, dynamic>{
          'barcode':
              mappedEntry['barcode'] ??
              mappedEntry['code'] ??
              mappedEntry['sku'],
          'name': mappedEntry['name'] ?? mappedEntry['product_name'],
          'category': mappedEntry['category'],
          'unitPrice':
              mappedEntry['unit_price'] ??
              mappedEntry['unitPrice'] ??
              mappedEntry['price'],
          'imageUrl': mappedEntry['image_url'] ?? mappedEntry['imageUrl'],
        };
        final product = _BoutikProduct.fromJson(mapped);
        if (product != null) loaded.add(product);
      }
      if (loaded.isEmpty || !mounted) return;

      setState(() {
        _catalog
          ..clear()
          ..addAll(loaded);
        _syncCatalogIndex();
        _alignSalesCategoryWithCatalog();
      });
      await _persistCatalogToLocal();
    } catch (_) {}
  }

  Future<void> _upsertProductToApi(_BoutikProduct product) async {
    try {
      final uri = _apiUri('/api/boutik/products');
      await http
          .post(
            uri,
            headers: const <String, String>{'Content-Type': 'application/json'},
            body: jsonEncode(<String, dynamic>{
              'resellerId': widget.resellerId,
              'barcode': product.barcode,
              'name': product.name,
              'category': product.category,
              'unitPrice': product.unitPrice,
              'stockQty': product.stockQty,
              'imageUrl': product.imageUrl,
              'currency': 'USD',
              'isActive': true,
            }),
          )
          .timeout(const Duration(seconds: 12));
    } catch (_) {}
  }

  Future<void> _deleteProductFromApiByBarcode(String barcode) async {
    final clean = barcode.trim();
    if (clean.isEmpty) return;
    try {
      final uri = _apiUri(
        '/api/boutik/products/barcode/${Uri.encodeComponent(clean)}',
        <String, String>{'resellerId': widget.resellerId},
      );
      await http.delete(uri).timeout(const Duration(seconds: 12));
    } catch (_) {}
  }

  Future<void> _initializeLocalState() async {
    await _loadCatalogFromLocal();
    await _loadHistoryFromLocal();
    await _loadProfileFromLocal();
    await _loadMerchantSummaryFromLocal();
    await _loadAskSezaFromLocal();
    await _loadProfileFromApi();
    await _loadCategoryFeesFromApi();
    await _loadCatalogFromApi();

    final category = (_businessCategory ?? '').trim();
    if (category.isNotEmpty) {
      await _seedCatalogForCategory(category, silent: true);
    }
    if (_isProfileComplete) {
      unawaited(_syncProfileToApi());
    }
    await _refreshMerchantSummary(silent: true);
    if (!mounted || _isProfileGateSatisfied) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(_openBusinessProfile(required: true));
    });
  }

  Future<void> _loadCatalogFromLocal() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_catalogStorageKey);
      if (raw == null || raw.trim().isEmpty) return;

      final decoded = jsonDecode(raw);
      if (decoded is! List) return;

      final loaded = <_BoutikProduct>[];
      for (final entry in decoded) {
        if (entry is! Map) continue;
        final mapped = entry.map(
          (key, value) => MapEntry(key.toString(), value),
        );
        final product = _BoutikProduct.fromJson(mapped);
        if (product != null) loaded.add(product);
      }
      if (loaded.isEmpty || !mounted) return;

      setState(() {
        _catalog
          ..clear()
          ..addAll(loaded);
        _syncCatalogIndex();
        _alignSalesCategoryWithCatalog();
      });
    } catch (_) {}
  }

  Future<void> _loadHistoryFromLocal() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_historyStorageKey);
      if (raw == null || raw.trim().isEmpty) return;

      final decoded = jsonDecode(raw);
      if (decoded is! List) return;

      final loaded = <_BoutikSaleRecord>[];
      for (final entry in decoded) {
        if (entry is! Map) continue;
        final mapped = entry.map(
          (key, value) => MapEntry(key.toString(), value),
        );
        final sale = _BoutikSaleRecord.fromJson(mapped);
        if (sale != null) loaded.add(sale);
      }
      if (!mounted) return;

      setState(() {
        _history
          ..clear()
          ..addAll(loaded)
          ..sort(
            (a, b) => b.createdAt.millisecondsSinceEpoch.compareTo(
              a.createdAt.millisecondsSinceEpoch,
            ),
          );
        _refreshTicketCounter();
      });
    } catch (_) {}
  }

  Future<void> _persistCatalogToLocal() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final payload = jsonEncode(_catalog.map((p) => p.toJson()).toList());
      await prefs.setString(_catalogStorageKey, payload);
    } catch (_) {}
  }

  Future<void> _persistHistoryToLocal() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final payload = jsonEncode(_history.map((s) => s.toJson()).toList());
      await prefs.setString(_historyStorageKey, payload);
    } catch (_) {}
  }

  Future<void> _syncSaleToApi(_BoutikSaleRecord sale) async {
    try {
      final uri = _apiUri('/api/boutik/sales');
      await http
          .post(
            uri,
            headers: const <String, String>{'Content-Type': 'application/json'},
            body: jsonEncode(<String, dynamic>{
              'resellerId': widget.resellerId,
              'saleRef': sale.id,
              'paymentMethod': sale.paymentMethod.label,
              'currency': 'USD',
              'createdAt': sale.createdAt.toIso8601String(),
              'lines': sale.lines
                  .map(
                    (line) => <String, dynamic>{
                      'barcode': line.barcode,
                      'name': line.name,
                      'category': line.category,
                      'quantity': line.quantity,
                      'unitPrice': line.unitPrice,
                      'currency': 'USD',
                    },
                  )
                  .toList(),
            }),
          )
          .timeout(const Duration(seconds: 15));
    } catch (_) {}
  }

  void _applySaleStockUpdate(_BoutikSaleRecord sale) {
    final updates = <String, int>{};
    for (final line in sale.lines) {
      updates.update(line.barcode, (value) => value + line.quantity,
          ifAbsent: () => line.quantity);
    }
    if (updates.isEmpty) return;
    setState(() {
      for (var i = 0; i < _catalog.length; i++) {
        final product = _catalog[i];
        final delta = updates[product.barcode];
        if (delta == null) continue;
        final nextStock = (product.stockQty - delta).clamp(0, 1 << 30);
        _catalog[i] = product.copyWith(stockQty: nextStock);
      }
      _syncCatalogIndex();
    });
    unawaited(_persistCatalogToLocal());
    for (final product in _catalog) {
      if (updates.containsKey(product.barcode)) {
        unawaited(_upsertProductToApi(product));
      }
    }
  }

  Future<void> _loadMerchantSummaryFromLocal() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_aiSummaryStorageKey);
      if (raw == null || raw.trim().isEmpty) return;

      final decoded = jsonDecode(raw);
      if (decoded is! Map) return;
      final mapped = decoded.map(
        (key, value) => MapEntry(key.toString(), value),
      );
      final source = (mapped['source'] ?? 'local').toString().trim();
      final model = (mapped['model'] ?? '').toString().trim();
      final summary = MerchantSummary.fromJson(
        mapped,
        source: source.isEmpty ? 'local' : source,
        model: model.isEmpty ? null : model,
      );
      if (!mounted) return;
      setState(() => _merchantSummary = summary);
    } catch (_) {}
  }

  Future<void> _persistMerchantSummaryToLocal() async {
    final summary = _merchantSummary;
    if (summary == null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_aiSummaryStorageKey, jsonEncode(summary.toJson()));
    } catch (_) {}
  }

  Future<void> _clearMerchantSummaryFromLocal() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_aiSummaryStorageKey);
    } catch (_) {}
  }

  Future<void> _loadAskSezaFromLocal() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_aiChatStorageKey);
      if (raw == null || raw.trim().isEmpty) return;

      final decoded = jsonDecode(raw);
      if (decoded is! Map) return;
      final mapped = decoded.map(
        (key, value) => MapEntry(key.toString(), value),
      );

      final loadedMessages = <MerchantChatMessage>[];
      final rawMessages = mapped['messages'];
      if (rawMessages is List) {
        for (final item in rawMessages) {
          if (item is! Map) continue;
          final entry = item.map(
            (key, value) => MapEntry(key.toString(), value),
          );
          final message = MerchantChatMessage.fromJson(entry);
          if (message.text.isNotEmpty) loadedMessages.add(message);
        }
      }

      final loadedSuggestions = <String>[];
      final rawSuggestions = mapped['suggestions'];
      if (rawSuggestions is List) {
        for (final item in rawSuggestions) {
          final text = item.toString().trim();
          if (text.isNotEmpty) loadedSuggestions.add(text);
        }
      }
      final loadedLanguage = SezaAiLanguage.sezaSupportPreferenceOrDefault(
        (mapped['language'] ?? '').toString().trim(),
      );

      if (!mounted) return;
      setState(() {
        _merchantAiLanguage = loadedLanguage;
        _askSezaMessages
          ..clear()
          ..addAll(loadedMessages);
        _askSezaSuggestions = loadedSuggestions.isNotEmpty
            ? loadedSuggestions
            : _defaultAskSezaSuggestionsFor(loadedLanguage);
      });
    } catch (_) {}
  }

  Future<void> _persistAskSezaToLocal() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final payload = <String, dynamic>{
        'language': _merchantAiLanguage.code,
        'messages': _askSezaMessages.map((item) => item.toJson()).toList(),
        'suggestions': _askSezaSuggestions,
      };
      await prefs.setString(_aiChatStorageKey, jsonEncode(payload));
    } catch (_) {}
  }

  bool get _isProfileComplete =>
      (_businessName ?? '').trim().isNotEmpty &&
      (_businessCategory ?? '').trim().isNotEmpty;

  bool get _isProfileGateSatisfied =>
      !_adminRequireProfile || _isProfileComplete;

  double get _effectivePosFeePercent =>
      (_posFeePercent ?? 0).clamp(0, 100).toDouble();

  bool get _categoryFeeModeEnabled =>
      _useCategoryPosFees || _categoryPosFeePercents.isNotEmpty;

  double _effectiveFeePercentForCategory(String category) {
    if (!_categoryFeeModeEnabled) return _effectivePosFeePercent;
    final key = _normalizeCategoryKey(category);
    if (key.isEmpty) return _effectivePosFeePercent;
    final direct = _categoryPosFeePercents[key];
    if (direct != null) return direct.clamp(0, 100).toDouble();

    final group = _categoryFeeGroup(category);
    if (group.isNotEmpty) {
      final grouped = _categoryPosFeePercents[group];
      if (grouped != null) return grouped.clamp(0, 100).toDouble();
    }

    for (final entry in _categoryPosFeePercents.entries) {
      final alias = entry.key;
      if (alias.length < 4) continue;
      if (key.contains(alias) || alias.contains(key)) {
        return entry.value.clamp(0, 100).toDouble();
      }
    }
    return _effectivePosFeePercent;
  }

  double _posFeeForCartLines() {
    var total = 0.0;
    for (final line in _cart) {
      final feePercent = _effectiveFeePercentForCategory(line.product.category);
      total += line.totalPrice * (feePercent / 100);
    }
    return total;
  }

  double _posFeeForSaleLines(List<_BoutikSaleLine> lines) {
    var total = 0.0;
    for (final line in lines) {
      final feePercent = _effectiveFeePercentForCategory(line.category);
      total += line.total * (feePercent / 100);
    }
    return total;
  }

  String get _posFeeLabel {
    if (_categoryFeeModeEnabled && _categoryPosFeePercents.isNotEmpty) {
      return 'Category POS fees';
    }
    return 'POS fee ${_effectivePosFeePercent.toStringAsFixed(2)}%';
  }

  double get _taxAmount => 0;

  double get _posFeeAmount => _posFeeForCartLines();

  double get _grandTotal => _subtotal + _taxAmount + _posFeeAmount;

  String get _businessTitle {
    final named = (_businessName ?? '').trim();
    if (named.isEmpty) return 'SEZA BOUTIK';
    return named;
  }

  String? get _businessSubtitle {
    final category = (_businessCategory ?? '').trim();
    if (category.isEmpty) return null;
    if (_categoryFeeModeEnabled && _categoryPosFeePercents.isNotEmpty) {
      return '$category • Category fees';
    }
    if (_effectivePosFeePercent <= 0) return category;
    return '$category • Fee ${_effectivePosFeePercent.toStringAsFixed(2)}%';
  }

  Future<void> _loadProfileFromLocal() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_profileStorageKey);
      if (raw == null || raw.trim().isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return;
      final mapped = decoded.map(
        (key, value) => MapEntry(key.toString(), value),
      );
      final profile = _BoutikBusinessProfile.fromJson(mapped);
      if (profile == null || !mounted) return;
      setState(() {
        _businessName = profile.businessName;
        _businessCategory = profile.businessCategory;
        _posFeePercent = profile.posFeePercent;
        _adminRequireProfile = profile.requireProfile;
        _useCategoryPosFees = profile.useCategoryPosFees;
        _categoryPosFeePercents
          ..clear()
          ..addAll(profile.categoryPosFeePercents);
      });
    } catch (_) {}
  }

  Future<void> _persistProfileToLocal() async {
    final profile = _BoutikBusinessProfile(
      businessName: (_businessName ?? '').trim(),
      businessCategory: (_businessCategory ?? '').trim(),
      posFeePercent: _posFeePercent,
      requireProfile: _adminRequireProfile,
      useCategoryPosFees: _useCategoryPosFees,
      categoryPosFeePercents: Map<String, double>.from(_categoryPosFeePercents),
    );
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_profileStorageKey, jsonEncode(profile.toJson()));
    } catch (_) {}
  }

  String _categorySeedGroup(String rawCategory) {
    final category = rawCategory.trim().toLowerCase();
    if (category.contains('grocery') ||
        category.contains('episri') ||
        category.contains('market') ||
        category.contains('supermarket')) {
      return 'grocery';
    }
    if (category.contains('restaurant') ||
        category.contains('manje') ||
        category.contains('fritay') ||
        category.contains('bakery') ||
        category.contains('boulangerie')) {
      return 'restaurant';
    }
    if (category.contains('pharmacy') ||
        category.contains('famasi') ||
        category.contains('medical')) {
      return 'pharmacy';
    }
    if (category.contains('electronics') ||
        category.contains('phone') ||
        category.contains('accessories') ||
        category.contains('electromenager') ||
        category.contains('cyber') ||
        category.contains('hardware') ||
        category.contains('quincaillerie') ||
        category.contains('auto') ||
        category.contains('pyes')) {
      return 'electronics';
    }
    if (category.contains('money transfer') || category.contains('services')) {
      return 'grocery';
    }
    if (category.contains('beauty') ||
        category.contains('cosmetics') ||
        category.contains('fashion') ||
        category.contains('shoes')) {
      return 'beauty';
    }
    return '';
  }

  List<_BoutikProduct> _starterProductsForCategory(String rawCategory) {
    switch (_categorySeedGroup(rawCategory)) {
      case 'grocery':
        return const <_BoutikProduct>[
          _BoutikProduct(
            barcode: '8600000001011',
            name: 'Rice 10lb',
            category: 'Grocery',
            unitPrice: 12.00,
          ),
          _BoutikProduct(
            barcode: '8600000001012',
            name: 'Beans 2lb',
            category: 'Grocery',
            unitPrice: 2.50,
          ),
          _BoutikProduct(
            barcode: '8600000001013',
            name: 'Vegetable Oil 1L',
            category: 'Grocery',
            unitPrice: 4.50,
          ),
          _BoutikProduct(
            barcode: '8600000001014',
            name: 'Sugar 2lb',
            category: 'Grocery',
            unitPrice: 2.10,
          ),
          _BoutikProduct(
            barcode: '8600000001015',
            name: 'Flour 2lb',
            category: 'Grocery',
            unitPrice: 1.95,
          ),
        ];
      case 'restaurant':
        return const <_BoutikProduct>[
          _BoutikProduct(
            barcode: '8600000002011',
            name: 'Fried Chicken Plate',
            category: 'Restaurant',
            unitPrice: 7.50,
          ),
          _BoutikProduct(
            barcode: '8600000002012',
            name: 'Rice & Beans Plate',
            category: 'Restaurant',
            unitPrice: 5.00,
          ),
          _BoutikProduct(
            barcode: '8600000002013',
            name: 'Spaghetti Plate',
            category: 'Restaurant',
            unitPrice: 4.50,
          ),
          _BoutikProduct(
            barcode: '8600000002014',
            name: 'Bottled Water',
            category: 'Restaurant',
            unitPrice: 1.00,
          ),
          _BoutikProduct(
            barcode: '8600000002015',
            name: 'Soft Drink',
            category: 'Restaurant',
            unitPrice: 1.50,
          ),
        ];
      case 'pharmacy':
        return const <_BoutikProduct>[
          _BoutikProduct(
            barcode: '8600000003011',
            name: 'Paracetamol 500mg',
            category: 'Pharmacy',
            unitPrice: 1.80,
          ),
          _BoutikProduct(
            barcode: '8600000003012',
            name: 'Cough Syrup',
            category: 'Pharmacy',
            unitPrice: 4.20,
          ),
          _BoutikProduct(
            barcode: '8600000003013',
            name: 'Vitamin C',
            category: 'Pharmacy',
            unitPrice: 3.50,
          ),
          _BoutikProduct(
            barcode: '8600000003014',
            name: 'Bandage Pack',
            category: 'Pharmacy',
            unitPrice: 2.20,
          ),
          _BoutikProduct(
            barcode: '8600000003015',
            name: 'Antiseptic 250ml',
            category: 'Pharmacy',
            unitPrice: 3.10,
          ),
        ];
      case 'electronics':
        return const <_BoutikProduct>[
          _BoutikProduct(
            barcode: '8600000004011',
            name: 'USB Cable',
            category: 'Electronics',
            unitPrice: 3.00,
          ),
          _BoutikProduct(
            barcode: '8600000004012',
            name: 'Phone Charger',
            category: 'Electronics',
            unitPrice: 6.50,
          ),
          _BoutikProduct(
            barcode: '8600000004013',
            name: 'Earphones',
            category: 'Electronics',
            unitPrice: 8.00,
          ),
          _BoutikProduct(
            barcode: '8600000004014',
            name: 'Power Bank 10,000mAh',
            category: 'Electronics',
            unitPrice: 18.00,
          ),
          _BoutikProduct(
            barcode: '8600000004015',
            name: 'Memory Card 32GB',
            category: 'Electronics',
            unitPrice: 9.00,
          ),
        ];
      case 'beauty':
        return const <_BoutikProduct>[
          _BoutikProduct(
            barcode: '8600000005011',
            name: 'Shampoo 400ml',
            category: 'Beauty',
            unitPrice: 4.00,
          ),
          _BoutikProduct(
            barcode: '8600000005012',
            name: 'Body Lotion',
            category: 'Beauty',
            unitPrice: 3.80,
          ),
          _BoutikProduct(
            barcode: '8600000005013',
            name: 'Hair Gel',
            category: 'Beauty',
            unitPrice: 2.90,
          ),
          _BoutikProduct(
            barcode: '8600000005014',
            name: 'Face Cream',
            category: 'Beauty',
            unitPrice: 5.20,
          ),
          _BoutikProduct(
            barcode: '8600000005015',
            name: 'Deodorant',
            category: 'Beauty',
            unitPrice: 3.25,
          ),
        ];
      default:
        return const <_BoutikProduct>[];
    }
  }

  bool _catalogLooksLikeBootstrapSeed() {
    const bootstrapCodes = <String>{
      '7501000111204',
      '7501000113550',
      '6111034001057',
      '6111255540013',
      '6111255541140',
      '6111255543328',
      '6111255542918',
      '6111255545513',
    };
    if (_catalog.length != bootstrapCodes.length) return false;
    final current = _catalog.map((e) => e.barcode).toSet();
    return current.length == bootstrapCodes.length &&
        current.containsAll(bootstrapCodes);
  }

  Future<void> _seedCatalogForCategory(
    String category, {
    bool silent = false,
  }) async {
    final suggestions = _starterProductsForCategory(category);
    if (suggestions.isEmpty || !mounted) return;

    var addedCount = 0;
    setState(() {
      if (_catalog.isEmpty || _catalogLooksLikeBootstrapSeed()) {
        _catalog
          ..clear()
          ..addAll(suggestions);
        addedCount = suggestions.length;
      } else {
        for (final suggestion in suggestions) {
          final exists = _catalog.any(
            (item) =>
                item.barcode == suggestion.barcode ||
                item.name.toLowerCase() == suggestion.name.toLowerCase(),
          );
          if (exists) continue;
          _catalog.add(suggestion);
          addedCount++;
        }
      }
      _syncCatalogIndex();
      _alignSalesCategoryWithCatalog();
    });

    if (addedCount > 0) {
      unawaited(_persistCatalogToLocal());
      if (!silent) {
        _showSnack('$addedCount produits suggérés ajoutés au catalogue.');
      }
    }
  }

  Future<void> _openBusinessProfile({bool required = false}) async {
    final result = await Navigator.push<_BoutikBusinessProfile>(
      context,
      MaterialPageRoute(
        builder: (_) => _BoutikBusinessProfilePage(
          ownerName: widget.agentName.isEmpty
              ? widget.resellerId
              : widget.agentName,
          initialName: (_businessName ?? '').trim(),
          initialCategory: (_businessCategory ?? '').trim(),
          required: required,
        ),
      ),
    );

    if (!mounted) return;
    if (result == null) {
      if (required) {
        _showSnack('Le profil entreprise est obligatoire pour continuer.');
      }
      return;
    }

    setState(() {
      _businessName = result.businessName;
      _businessCategory = result.businessCategory;
    });
    await _persistProfileToLocal();
    await _syncProfileToApi();
    await _seedCatalogForCategory(result.businessCategory);
  }

  void _switchTab(int index) {
    if (index == _selectedTabIndex) return;
    setState(() {
      _tabBackStack.add(_selectedTabIndex);
      _selectedTabIndex = index;
    });
  }

  void _goToPreviousTabOrSales() {
    if (_selectedTabIndex == 0) return;
    setState(() {
      var previous = _tabBackStack.isNotEmpty ? _tabBackStack.removeLast() : 0;
      if (previous == _selectedTabIndex) previous = 0;
      _selectedTabIndex = previous;
    });
  }

  void _refreshTicketCounter() {
    var maxTicket = 1200;
    final regex = RegExp(r'(\d+)$');
    for (final sale in _history) {
      final match = regex.firstMatch(sale.id);
      if (match == null) continue;
      final value = int.tryParse(match.group(1) ?? '');
      if (value != null && value > maxTicket) {
        maxTicket = value;
      }
    }
    _ticketCounter = maxTicket;
  }

  void _alignSalesCategoryWithCatalog() {
    final categories = _categories(includeAll: true);
    if (categories.contains(_salesCategory)) return;
    _salesCategory = 'All';
  }

  String _formatMoney(double amount) => '\$${amount.toStringAsFixed(2)}';

  String _pad2(int value) => value.toString().padLeft(2, '0');

  String _formatDate(DateTime date) {
    return '${date.year}-${_pad2(date.month)}-${_pad2(date.day)}';
  }

  String _formatTime(DateTime date) {
    return '${_pad2(date.hour)}:${_pad2(date.minute)}';
  }

  String _formatDateTime(DateTime date) {
    return '${_formatDate(date)} ${_formatTime(date)}';
  }

  String _dayShort(DateTime date) {
    const days = <String>['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return days[(date.weekday - 1).clamp(0, 6)];
  }

  String _generateLocalBarcode() =>
      DateTime.now().millisecondsSinceEpoch.toString();

  bool _isRemoteImage(String value) {
    final lower = value.toLowerCase();
    return lower.startsWith('http://') || lower.startsWith('https://');
  }

  bool _isDataImage(String value) {
    return value.toLowerCase().startsWith('data:image');
  }

  String? _firstNonEmpty(Map map, List<String> keys) {
    for (final key in keys) {
      final value = map[key];
      if (value is String && value.trim().isNotEmpty) return value.trim();
    }
    return null;
  }

  Future<_BoutikExternalProduct?> _lookupExternalProduct(String barcode) async {
    try {
      final uri = Uri.parse(
        'https://world.openfoodfacts.org/api/v2/product/$barcode.json'
        '?fields=product_name,generic_name,brands,image_front_url,image_url,image_small_url,categories_tags',
      );
      final response = await http.get(uri).timeout(const Duration(seconds: 7));
      if (response.statusCode != 200) return null;

      final decoded = jsonDecode(response.body);
      if (decoded is! Map) return null;
      final productRaw = decoded['product'];
      if (productRaw is! Map) return null;

      final name = _firstNonEmpty(productRaw, const <String>[
        'product_name',
        'generic_name',
        'brands',
      ]);
      final imageUrl = _firstNonEmpty(productRaw, const <String>[
        'image_front_url',
        'image_url',
        'image_small_url',
      ]);

      String? category;
      final tagsRaw = productRaw['categories_tags'];
      if (tagsRaw is List && tagsRaw.isNotEmpty) {
        final firstTag = tagsRaw.first.toString().trim();
        if (firstTag.isNotEmpty) {
          final normalized = firstTag
              .split(':')
              .last
              .replaceAll('-', ' ')
              .trim();
          if (normalized.isNotEmpty) {
            category =
                '${normalized[0].toUpperCase()}${normalized.substring(1).toLowerCase()}';
          }
        }
      }

      if ((name == null || name.isEmpty) &&
          (imageUrl == null || imageUrl.isEmpty) &&
          (category == null || category.isEmpty)) {
        return null;
      }
      return _BoutikExternalProduct(
        name: name,
        imageUrl: imageUrl,
        category: category,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> _tryAttachImageFromLookup(String barcode) async {
    if (_imageLookupInFlight.contains(barcode)) return;
    _imageLookupInFlight.add(barcode);
    try {
      final lookedUp = await _lookupExternalProduct(barcode);
      final imageUrl = (lookedUp?.imageUrl ?? '').trim();
      if (!mounted || imageUrl.isEmpty) return;

      var changed = false;
      setState(() {
        final catalogIndex = _catalog.indexWhere((p) => p.barcode == barcode);
        if (catalogIndex < 0) return;
        final current = _catalog[catalogIndex];
        if ((current.imageUrl ?? '').trim().isNotEmpty) return;

        final updated = current.copyWith(imageUrl: imageUrl);
        _catalog[catalogIndex] = updated;
        _catalogByBarcode[barcode] = updated;
        changed = true;

        for (final line in _cart) {
          if (line.product.barcode == barcode) line.product = updated;
        }
      });
      if (changed) unawaited(_persistCatalogToLocal());
    } finally {
      _imageLookupInFlight.remove(barcode);
    }
  }

  Widget _productImageThumb(
    _BoutikProduct product, {
    double size = 46,
    bool showPlaceholderBorder = true,
  }) {
    final ref = (product.imageUrl ?? '').trim();
    final borderRadius = BorderRadius.circular(10);

    Widget placeholder() {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: const Color(0xFF0F172A),
          borderRadius: borderRadius,
          border: showPlaceholderBorder
              ? Border.all(color: ServiceMenuScreen.stroke)
              : null,
        ),
        child: const Icon(
          Icons.inventory_2_rounded,
          color: ServiceMenuScreen.muted,
          size: 20,
        ),
      );
    }

    if (ref.isEmpty) return placeholder();

    Widget imageWidget;
    if (_isRemoteImage(ref)) {
      imageWidget = Image.network(
        ref,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => placeholder(),
      );
    } else if (_isDataImage(ref)) {
      try {
        final comma = ref.indexOf(',');
        if (comma <= 0 || comma >= ref.length - 1) {
          imageWidget = placeholder();
        } else {
          final bytes = base64Decode(ref.substring(comma + 1));
          imageWidget = Image.memory(
            bytes,
            width: size,
            height: size,
            fit: BoxFit.cover,
            errorBuilder: (context, error, stackTrace) => placeholder(),
          );
        }
      } catch (_) {
        imageWidget = placeholder();
      }
    } else {
      imageWidget = Image.asset(
        ref,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => placeholder(),
      );
    }

    return ClipRRect(
      borderRadius: borderRadius,
      child: SizedBox(width: size, height: size, child: imageWidget),
    );
  }

  void _showSnack(String message) {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger?.hideCurrentSnackBar();
    messenger?.showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _confirmExitToServices() async {
    final shouldExit = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: ServiceMenuScreen.card,
          title: const Text(
            'Quitter Seza Boutik ?',
            style: TextStyle(color: ServiceMenuScreen.ink),
          ),
          content: const Text(
            'Appuyez sur Reject pour quitter cette page et revenir aux Services.',
            style: TextStyle(color: ServiceMenuScreen.muted),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Rester'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFB91C1C),
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Reject'),
            ),
          ],
        );
      },
    );

    if (shouldExit != true || !mounted) return;
    Navigator.pop(context);
  }

  void _handleBackIntent() {
    if (_selectedTabIndex != 0) {
      _goToPreviousTabOrSales();
      return;
    }
    unawaited(_confirmExitToServices());
  }

  void _openCurrentOrderTab() {
    _switchTab(1);
    setState(() => _ordersView = _BoutikOrdersView.orders);
  }

  Future<void> _handleCurrentTotalTap() async {
    _openCurrentOrderTab();
    if (_cart.isEmpty) {
      _showSnack('No item in current order.');
      return;
    }
    final subtotal = _subtotal;
    final tax = _taxAmount;
    final posFee = _posFeeAmount;
    final total = _grandTotal;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        Widget row(String label, String value, {bool highlight = false}) {
          return Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    color: highlight
                        ? ServiceMenuScreen.ink
                        : ServiceMenuScreen.muted,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Text(
                value,
                style: TextStyle(
                  color: highlight
                      ? ServiceMenuScreen.moncashOrange
                      : ServiceMenuScreen.ink,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          );
        }

        return AlertDialog(
          backgroundColor: ServiceMenuScreen.card,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: const Text(
            'Order Totals',
            style: TextStyle(
              color: ServiceMenuScreen.ink,
              fontWeight: FontWeight.w900,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              row('Subtotal', _formatMoney(subtotal)),
              const SizedBox(height: 8),
              row('Tax', _formatMoney(tax)),
              const SizedBox(height: 8),
              row(_posFeeLabel, _formatMoney(posFee)),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 10),
                child: Divider(color: ServiceMenuScreen.stroke, height: 1),
              ),
              row('Total', _formatMoney(total), highlight: true),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Close'),
            ),
          ],
        );
      },
    );
  }

  int get _itemCount => _cart.fold<int>(0, (sum, line) => sum + line.quantity);

  double get _subtotal =>
      _cart.fold<double>(0, (sum, line) => sum + line.totalPrice);

  Future<String?> _scanBarcode() {
    return Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => const _BoutikBarcodeScannerPage()),
    );
  }

  Future<void> _scanAndAddToOrder() async {
    if (!_isProfileGateSatisfied) {
      await _openBusinessProfile(required: true);
      if (!_isProfileGateSatisfied || !mounted) return;
    }

    final scanned = await _scanBarcode();
    if (!mounted || scanned == null) return;
    final barcode = scanned.replaceAll(RegExp(r'\s+'), '').trim();
    if (barcode.isEmpty) return;

    final existing = _catalogByBarcode[barcode];
    if (existing != null) {
      await _addToCartGuarded(existing);
      return;
    }

    _showSnack('Produit non trouvé. Ajoutez-le maintenant.');
    await _openAddBusinessProduct(
      initialBarcode: barcode,
      addToCartAfterSave: true,
      autoLookupInitialBarcode: true,
    );
  }

  Future<void> _openAddBusinessProduct({
    String? initialBarcode,
    _BoutikProduct? editing,
    bool addToCartAfterSave = false,
    bool autoLookupInitialBarcode = false,
  }) async {
    final created = await Navigator.push<_BoutikProduct>(
      context,
      MaterialPageRoute(
        builder: (_) => _BoutikAddProductPage(
          initialBarcode:
              editing?.barcode ?? initialBarcode ?? _generateLocalBarcode(),
          existingCatalog: _catalog,
          lookupExternalProduct: _lookupExternalProduct,
          initialProduct: editing,
          autoLookupInitialBarcode: autoLookupInitialBarcode,
        ),
      ),
    );

    if (!mounted || created == null) return;

    final previousBarcode = editing?.barcode;
    _BoutikProduct productForCart = created;

    setState(() {
      final replaceBarcode = previousBarcode ?? created.barcode;
      var existingIndex = _catalog.indexWhere(
        (p) => p.barcode == replaceBarcode,
      );

      if (existingIndex < 0 && previousBarcode != null) {
        existingIndex = _catalog.indexWhere(
          (p) => p.barcode == created.barcode,
        );
      }

      if (existingIndex >= 0) {
        _catalog[existingIndex] = created;
      } else {
        final duplicate = _catalog.indexWhere(
          (p) => p.barcode == created.barcode,
        );
        if (duplicate >= 0) {
          _catalog[duplicate] = created;
        } else {
          _catalog.insert(0, created);
        }
      }

      _syncCatalogIndex();
      _alignSalesCategoryWithCatalog();

      final oldCode = previousBarcode ?? created.barcode;
      _replaceProductInCart(oldCode: oldCode, replacement: created);
      productForCart = _catalogByBarcode[created.barcode] ?? created;
    });

    unawaited(_persistCatalogToLocal());
    unawaited(_upsertProductToApi(created));
    if (addToCartAfterSave) {
      await _addToCartGuarded(productForCart);
    }
  }

  void _replaceProductInCart({
    required String oldCode,
    required _BoutikProduct replacement,
  }) {
    var oldQuantity = 0;
    for (var i = _cart.length - 1; i >= 0; i--) {
      if (_cart[i].product.barcode == oldCode) {
        oldQuantity += _cart[i].quantity;
        _cart.removeAt(i);
      }
    }

    if (oldQuantity == 0) return;

    final existingIndex = _cart.indexWhere(
      (line) => line.product.barcode == replacement.barcode,
    );
    if (existingIndex >= 0) {
      _cart[existingIndex].quantity += oldQuantity;
      _cart[existingIndex].product = replacement;
      return;
    }

    _cart.add(_BoutikCartLine(product: replacement, quantity: oldQuantity));
  }

  void _addToCart(_BoutikProduct product) {
    setState(() {
      final existingIndex = _cart.indexWhere(
        (line) => line.product.barcode == product.barcode,
      );
      if (existingIndex >= 0) {
        _cart[existingIndex].quantity += 1;
      } else {
        _cart.add(_BoutikCartLine(product: product, quantity: 1));
      }
      _ordersView = _BoutikOrdersView.orders;
    });
    if ((product.imageUrl ?? '').trim().isEmpty) {
      unawaited(_tryAttachImageFromLookup(product.barcode));
    }
    _showSnack('${product.name} ajouté à la commande.');
  }

  Future<void> _addToCartGuarded(_BoutikProduct product) async {
    if (!_isProfileGateSatisfied) {
      await _openBusinessProfile(required: true);
      if (!_isProfileGateSatisfied || !mounted) return;
    }
    _addToCart(product);
  }

  void _changeQuantity(_BoutikCartLine line, int delta) {
    setState(() {
      line.quantity += delta;
      if (line.quantity <= 0) {
        _cart.remove(line);
      }
    });
  }

  void _removeLine(_BoutikCartLine line) {
    setState(() => _cart.remove(line));
    _showSnack('${line.product.name} retiré de la commande.');
  }

  void _clearCart() {
    if (_cart.isEmpty) return;
    setState(_cart.clear);
    _showSnack('Commande effacée.');
  }

  Future<void> _deleteProduct(_BoutikProduct product) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: ServiceMenuScreen.card,
          title: const Text(
            'Supprimer ce produit ?',
            style: TextStyle(color: ServiceMenuScreen.ink),
          ),
          content: Text(
            '${product.name} sera retiré du catalogue.',
            style: const TextStyle(color: ServiceMenuScreen.muted),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Annuler'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFB91C1C),
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Supprimer'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    setState(() {
      _catalog.removeWhere((p) => p.barcode == product.barcode);
      _catalogByBarcode.remove(product.barcode);
      _cart.removeWhere((line) => line.product.barcode == product.barcode);
      _alignSalesCategoryWithCatalog();
    });

    unawaited(_persistCatalogToLocal());
    unawaited(_deleteProductFromApiByBarcode(product.barcode));
    _showSnack('Produit supprimé.');
  }

  String _extractApiError(Map<String, dynamic> data, int statusCode) {
    final direct = <dynamic>[data['error'], data['message'], data['detail']];
    for (final raw in direct) {
      final text = (raw ?? '').toString().trim();
      if (text.isNotEmpty) return text;
    }
    final nested = _asJsonMap(data['data']);
    for (final raw in <dynamic>[nested['error'], nested['message']]) {
      final text = (raw ?? '').toString().trim();
      if (text.isNotEmpty) return text;
    }
    return 'Request failed (HTTP $statusCode).';
  }

  String _stripeCurrencyForTapToPay() => 'usd';

  int? _stripeAmountMinorForTotal(double totalAmount, String currency) {
    if (!(totalAmount > 0)) return null;
    if (_stripeZeroDecimalCurrencies.contains(currency)) {
      return totalAmount.round();
    }
    return (totalAmount * 100).round();
  }

  Future<String> _fetchTapToPayConnectionToken() async {
    final resp = await http
        .post(
          _apiUri('/api/esim/airalo/stripe/terminal/connection-token'),
          headers: const <String, String>{'Accept': 'application/json'},
        )
        .timeout(const Duration(seconds: 25));
    final data = await _readJson(resp);
    if (resp.statusCode < 200 ||
        resp.statusCode >= 300 ||
        data['ok'] == false) {
      throw _BoutikApiException(_extractApiError(data, resp.statusCode));
    }
    final payload = _asJsonMap(data['data']);
    final rawSecret = payload['secret'] ?? data['secret'];
    final secret = (rawSecret ?? '').toString().trim();
    if (secret.isEmpty) {
      throw const _BoutikApiException(
        'Stripe connection token missing from backend response.',
      );
    }
    return secret;
  }

  Future<void> _ensureTapToPayPermissions() async {
    final statuses = await <Permission>[
      Permission.locationWhenInUse,
      Permission.bluetooth,
      Permission.bluetoothScan,
      Permission.bluetoothConnect,
    ].request();
    final denied = statuses.values.any((status) => !status.isGranted);
    if (denied) {
      throw const _BoutikApiException(
        'Tap to Pay requires Location and Bluetooth permissions on this POS.',
      );
    }
  }

  Future<void> _ensureTapToPayTerminalInitialized() async {
    if (stripe_terminal.Terminal.isInitialized) return;
    await stripe_terminal.Terminal.initTerminal(
      shouldPrintLogs: kDebugMode,
      fetchToken: _fetchTapToPayConnectionToken,
    );
  }

  Future<stripe_terminal.Location?> _pickTapToPayLocation(
    List<stripe_terminal.Location> locations,
  ) async {
    if (!mounted || locations.isEmpty) return null;
    if (locations.length == 1) return locations[0];
    return showModalBottomSheet<stripe_terminal.Location>(
      context: context,
      backgroundColor: ServiceMenuScreen.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (_) {
        String title(stripe_terminal.Location location) {
          final name = (location.displayName ?? '').trim();
          if (name.isNotEmpty) return name;
          final id = (location.id ?? '').trim();
          if (id.isNotEmpty) return id;
          return 'Stripe Location';
        }

        String subtitle(stripe_terminal.Location location) {
          final city = (location.address?.city ?? '').trim();
          final country = (location.address?.country ?? '').trim();
          final parts = <String>[
            if (city.isNotEmpty) city,
            if (country.isNotEmpty) country.toUpperCase(),
          ];
          if (parts.isNotEmpty) return parts.join(', ');
          final id = (location.id ?? '').trim();
          return id.isEmpty ? 'No location details' : id;
        }

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Choose Stripe Location',
                  style: TextStyle(
                    color: ServiceMenuScreen.ink,
                    fontWeight: FontWeight.w900,
                    fontSize: 18,
                  ),
                ),
                const SizedBox(height: 10),
                for (final location in locations) ...[
                  InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => Navigator.of(context).pop(location),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF111827),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: ServiceMenuScreen.stroke),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.storefront_rounded,
                            color: ServiceMenuScreen.moncashOrange,
                            size: 20,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  title(location),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: ServiceMenuScreen.ink,
                                    fontWeight: FontWeight.w900,
                                    fontSize: 14,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  subtitle(location),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: ServiceMenuScreen.muted,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (location != locations.last) const SizedBox(height: 8),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  bool _isTapToPayUnsupportedCode(stripe_terminal.TerminalExceptionCode code) {
    switch (code) {
      case stripe_terminal.TerminalExceptionCode.tapToPayUnsupportedDevice:
      case stripe_terminal
          .TerminalExceptionCode
          .tapToPayUnsupportedOperatingSystemVersion:
      case stripe_terminal.TerminalExceptionCode.tapToPayUnsupportedProcessor:
      case stripe_terminal.TerminalExceptionCode.nfcDisabled:
      case stripe_terminal
          .TerminalExceptionCode
          .unsupportedMobileDeviceConfiguration:
      case stripe_terminal.TerminalExceptionCode.tapToPayDeviceTampered:
      case stripe_terminal.TerminalExceptionCode.tapToPayInsecureEnvironment:
      case stripe_terminal.TerminalExceptionCode.tapToPayDebugNotSupported:
        return true;
      default:
        return false;
    }
  }

  String _tapToPayErrorMessage(stripe_terminal.TerminalException err) {
    if (err.code ==
        stripe_terminal.TerminalExceptionCode.tapToPayDebugNotSupported) {
      return 'Tap to Pay on Android is blocked in debug builds. Use release build.';
    }
    if (err.code ==
        stripe_terminal.TerminalExceptionCode.featureNotEnabledOnAccount) {
      return 'Tap to Pay is not enabled on this Stripe account yet.';
    }
    if (_isTapToPayUnsupportedCode(err.code)) {
      return 'This POS does not meet Stripe Tap to Pay requirements.';
    }
    final msg = err.message.trim();
    if (msg.isNotEmpty) return msg;
    return 'Tap to Pay failed on this POS.';
  }

  String _humanizeMoncashError(String raw) {
    final msg = raw.trim();
    final low = msg.toLowerCase();
    if (low.contains('oauth/token') &&
        (low.contains('401') || low.contains('unauthorized'))) {
      return 'MonCash merchant account rejected (401). Reconnect MonCash credentials.';
    }
    if (low.contains('unauthorized')) {
      return 'MonCash request unauthorized. Verify reseller MonCash account.';
    }
    return msg;
  }

  String _normalizeMoncashStatus(dynamic raw) {
    return (raw ?? '').toString().trim().toUpperCase();
  }

  bool _isMoncashSuccessStatus(String status) {
    const ok = <String>{
      'CONFIRMED',
      'PAID',
      'SUCCESS',
      'SUCCESSFUL',
      'SUCCEEDED',
      'COMPLETED',
      'COMPLETE',
      'APPROVED',
    };
    return ok.contains(status);
  }

  bool _isMoncashFailedStatus(String status) {
    const ko = <String>{
      'REJECTED',
      'CANCELLED',
      'CANCELED',
      'FAILED',
      'FAILURE',
      'DECLINED',
      'ERROR',
      'VOID',
      'EXPIRED',
    };
    return ko.contains(status);
  }

  Future<bool> _ensureMoncashMerchantReady() async {
    try {
      final uri = _apiUri('/api/pos/moncash/account-status', <String, String>{
        'resellerId': widget.resellerId,
      });
      final resp = await http.get(uri).timeout(const Duration(seconds: 12));
      final data = await _readJson(resp);
      if (resp.statusCode == 200 &&
          data['ok'] == true &&
          data['configured'] != true) {
        throw const _BoutikApiException(
          'MonCash merchant account is not connected. Configure MonCash first.',
        );
      }
    } catch (err) {
      if (err is _BoutikApiException) rethrow;
    }
    return true;
  }

  Future<String?> _fetchMoncashGatewayStatus(String reference) async {
    final endpoints = <String>[
      '/api/pos/moncash/status/${Uri.encodeComponent(reference)}',
      '/api/reseller/moncash/status/${Uri.encodeComponent(reference)}',
    ];
    for (final ep in endpoints) {
      try {
        final uri = _apiUri(ep, <String, String>{
          'resellerId': widget.resellerId,
          'verify': '1',
        });
        final resp = await http.get(uri).timeout(const Duration(seconds: 20));
        final decoded = await _readJson(resp);
        if (resp.statusCode == 200 && decoded['ok'] == true) {
          final recharge = _asJsonMap(decoded['recharge']);
          final status = _normalizeMoncashStatus(
            recharge['status'] ??
                decoded['status'] ??
                decoded['paymentStatus'] ??
                decoded['payment_status'],
          );
          if (status.isNotEmpty) return status;
        }
      } catch (_) {}
    }
    return null;
  }

  Future<bool> _waitForMoncashGatewayCompletion(
    String reference, {
    int maxAttempts = 90,
  }) async {
    for (var attempt = 0; attempt < maxAttempts; attempt++) {
      final status = await _fetchMoncashGatewayStatus(reference);
      if (status != null && status.isNotEmpty) {
        if (_isMoncashSuccessStatus(status)) return true;
        if (_isMoncashFailedStatus(status)) return false;
      }
      if (attempt < maxAttempts - 1) {
        await Future<void>.delayed(const Duration(seconds: 2));
      }
    }
    return false;
  }

  Future<_BoutikProcessedPayment?> _runMoncashGatewayPayment(
    double totalAmount,
  ) async {
    if (!(totalAmount > 0)) {
      throw const _BoutikApiException('Invalid MonCash amount.');
    }

    await _ensureMoncashMerchantReady();
    await _showPaymentProcessingDialog(
      title: 'Preparing MonCash Payment',
      message: 'Creating MonCash payment request...',
      duration: const Duration(milliseconds: 900),
    );

    final payload = jsonEncode(<String, dynamic>{
      'amountHTG': totalAmount,
      'moncashPhone': '',
      'agentName': widget.agentName,
      'resellerId': widget.resellerId,
      'saleType': 'boutik',
      'customerPhone': '',
    });

    final endpoints = <String>[
      '/api/reseller/wallet/moncash-request',
      '/api/pos/wallet/moncash-request',
      '/api/pos/moncash/request',
      '/api/moncash-request',
    ];

    Map<String, dynamic>? data;
    String? lastError;
    for (final ep in endpoints) {
      final uri = _apiUri(ep);
      final resp = await http
          .post(
            uri,
            headers: const <String, String>{'Content-Type': 'application/json'},
            body: payload,
          )
          .timeout(const Duration(seconds: 25));
      final decoded = await _readJson(resp);
      if (resp.statusCode == 200 &&
          decoded['ok'] == true &&
          decoded['redirectUrl'] != null) {
        data = decoded;
        break;
      }
      lastError = _humanizeMoncashError(
        (decoded['error'] ?? 'HTTP ${resp.statusCode} on $ep').toString(),
      );
    }

    if (data == null) {
      throw _BoutikApiException(
        lastError ?? 'Failed to create MonCash payment.',
      );
    }

    final reference = (data['reference'] ?? '').toString().trim();
    final redirectUrl = (data['redirectUrl'] ?? '').toString().trim();
    final link = Uri.tryParse(redirectUrl);
    if (link == null) {
      throw const _BoutikApiException('Invalid MonCash redirectUrl.');
    }

    final opened = await launchUrl(link, mode: LaunchMode.externalApplication);
    if (!opened) {
      throw const _BoutikApiException('Unable to open MonCash payment page.');
    }

    _showSnack(
      reference.isEmpty
          ? 'MonCash redirect opened.'
          : 'MonCash redirect opened. Ref: $reference',
    );

    if (reference.isEmpty) {
      return _BoutikProcessedPayment(
        method: _BoutikPaymentMethod.mobile,
        amount: totalAmount,
        reference: 'MONCASH-${DateTime.now().millisecondsSinceEpoch}',
      );
    }

    final paid = await _waitForMoncashGatewayCompletion(reference);
    if (!paid) return null;

    return _BoutikProcessedPayment(
      method: _BoutikPaymentMethod.mobile,
      amount: totalAmount,
      reference: reference,
    );
  }

  Future<bool> _confirmStripeCardFallback() async {
    final out = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: ServiceMenuScreen.card,
          title: const Text(
            'Tap to Pay Unavailable',
            style: TextStyle(color: ServiceMenuScreen.ink),
          ),
          content: const Text(
            'Use Stripe Checkout fallback for debit/credit card payment?',
            style: TextStyle(color: ServiceMenuScreen.muted),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: ServiceMenuScreen.moncashOrange,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Use Stripe Checkout'),
            ),
          ],
        );
      },
    );
    return out == true;
  }

  Future<bool> _waitForStripeCheckoutCompletion(
    String sessionId, {
    int maxAttempts = 90,
  }) async {
    for (var attempt = 0; attempt < maxAttempts; attempt++) {
      try {
        final uri = _apiUri(
          '/api/esim/airalo/stripe/checkout-session/${Uri.encodeComponent(sessionId)}',
        );
        final resp = await http.get(uri).timeout(const Duration(seconds: 20));
        final data = await _readJson(resp);
        if (resp.statusCode >= 200 &&
            resp.statusCode < 300 &&
            data['ok'] != false) {
          final payload = _asJsonMap(data['data']);
          final isPaid = _asBool(payload['isPaid']) || _asBool(payload['paid']);
          final status = (payload['status'] ?? '')
              .toString()
              .trim()
              .toLowerCase();
          final paymentStatus =
              (payload['paymentStatus'] ?? payload['payment_status'] ?? '')
                  .toString()
                  .trim()
                  .toLowerCase();
          if (isPaid || paymentStatus == 'paid' || status == 'complete') {
            return true;
          }
          if (status == 'expired' ||
              status == 'canceled' ||
              status == 'cancelled') {
            return false;
          }
        }
      } catch (_) {}

      if (attempt < maxAttempts - 1) {
        await Future<void>.delayed(const Duration(seconds: 2));
      }
    }
    return false;
  }

  Future<_BoutikProcessedPayment?> _runStripeCheckoutCardPayment(
    double totalAmount,
  ) async {
    if (!(totalAmount > 0)) {
      throw const _BoutikApiException('Invalid Stripe Checkout amount.');
    }
    final resp = await http
        .post(
          _apiUri('/api/esim/airalo/stripe/checkout-session'),
          headers: const <String, String>{
            'Accept': 'application/json',
            'Content-Type': 'application/json',
          },
          body: jsonEncode(<String, dynamic>{
            'packageId': 'boutik_sale',
            'quantity': 1,
            'amount': totalAmount,
            'currency': 'USD',
            'packageName': 'Boutik Sale ${_formatMoney(totalAmount)}',
            'countryCode': 'HT',
            'email': null,
            'phone': null,
          }),
        )
        .timeout(const Duration(seconds: 35));
    final data = await _readJson(resp);
    if (resp.statusCode < 200 ||
        resp.statusCode >= 300 ||
        data['ok'] == false) {
      throw _BoutikApiException(
        (data['error'] ?? data['message'] ?? 'Stripe Checkout unavailable.')
            .toString(),
      );
    }

    final payload = _asJsonMap(data['data']);
    final sessionId =
        (payload['sessionId'] ?? payload['session_id'] ?? payload['id'] ?? '')
            .toString()
            .trim();
    final checkoutUrl =
        (payload['checkoutUrl'] ??
                payload['checkout_url'] ??
                payload['url'] ??
                payload['session_url'] ??
                '')
            .toString()
            .trim();
    if (sessionId.isEmpty) {
      throw const _BoutikApiException('Stripe sessionId missing.');
    }
    if (checkoutUrl.isEmpty) {
      throw const _BoutikApiException('Stripe checkoutUrl missing.');
    }

    final link = Uri.tryParse(checkoutUrl);
    if (link == null) {
      throw const _BoutikApiException('Invalid Stripe checkout URL.');
    }
    final opened = await launchUrl(link, mode: LaunchMode.externalApplication);
    if (!opened) {
      throw const _BoutikApiException('Unable to open Stripe Checkout.');
    }
    _showSnack('Stripe Checkout opened. Complete debit/credit card payment.');

    final paid = await _waitForStripeCheckoutCompletion(sessionId);
    if (!paid) return null;
    return _BoutikProcessedPayment(
      method: _BoutikPaymentMethod.card,
      amount: totalAmount,
      reference: 'STRIPE-CHK-$sessionId',
    );
  }

  Future<_BoutikProcessedPayment?> _runStripeTapToPayCardPayment(
    double totalAmount,
  ) async {
    try {
      await _ensureTapToPayPermissions();
      await _ensureTapToPayTerminalInitialized();
      final terminal = stripe_terminal.Terminal.instance;

      final supportsTapToPay = await terminal.supportsReadersOfType(
        discoveryConfiguration:
            const stripe_terminal.TapToPayDiscoveryConfiguration(
              isSimulated: false,
            ),
      );
      if (!supportsTapToPay) {
        throw const _BoutikApiException(
          'This POS does not support Tap to Pay on Android.',
        );
      }

      final currency = _stripeCurrencyForTapToPay();
      final amountMinor = _stripeAmountMinorForTotal(totalAmount, currency);
      if (amountMinor == null || amountMinor <= 0) {
        throw const _BoutikApiException('Invalid amount for Tap to Pay.');
      }

      stripe_terminal.Reader? connectedReader = await terminal
          .getConnectedReader();
      if (connectedReader?.deviceType != stripe_terminal.DeviceType.tapToPay) {
        if (connectedReader != null) {
          await terminal.disconnectReader();
          connectedReader = null;
        }

        final locations = (await terminal.listLocations(
          limit: 20,
        )).where((loc) => (loc.id ?? '').trim().isNotEmpty).toList();
        if (locations.isEmpty) {
          throw const _BoutikApiException(
            'No Stripe Terminal location found. Create one in Stripe dashboard.',
          );
        }

        final selectedLocation = await _pickTapToPayLocation(locations);
        if (selectedLocation == null) return null;
        final locationId = (selectedLocation.id ?? '').trim();
        if (locationId.isEmpty) {
          throw const _BoutikApiException(
            'Selected Stripe location is invalid.',
          );
        }

        final discoveredReaderEvents = await terminal
            .discoverReaders(
              const stripe_terminal.TapToPayDiscoveryConfiguration(
                isSimulated: false,
              ),
            )
            .take(1)
            .toList()
            .timeout(const Duration(seconds: 35));
        final discoveredReaders = discoveredReaderEvents.isEmpty
            ? const <stripe_terminal.Reader>[]
            : discoveredReaderEvents[0];
        if (discoveredReaders.isEmpty) {
          throw const _BoutikApiException(
            'No Tap-to-Pay reader discovered on this POS.',
          );
        }

        connectedReader = await terminal.connectReader(
          discoveredReaders[0],
          configuration: stripe_terminal.TapToPayConnectionConfiguration(
            locationId: locationId,
            readerDelegate: null,
          ),
        );
      }

      _showSnack(
        'Tap card now on ${connectedReader?.label ?? connectedReader?.serialNumber ?? 'this POS'}.',
      );

      final createdIntent = await terminal.createPaymentIntent(
        stripe_terminal.PaymentIntentParameters(
          amount: amountMinor,
          currency: currency,
          captureMethod: stripe_terminal.CaptureMethod.automatic,
          metadata: <String, String>{
            'source': 'seza_boutik_taptopay',
            'resellerId': widget.resellerId,
          },
          description: 'Boutik POS payment',
        ),
      );

      final collectedIntent = await terminal.collectPaymentMethod(
        createdIntent,
        customerCancellationEnabled: true,
      );
      final confirmedIntent = await terminal.confirmPaymentIntent(
        collectedIntent,
      );

      switch (confirmedIntent.status) {
        case stripe_terminal.PaymentIntentStatus.succeeded:
        case stripe_terminal.PaymentIntentStatus.processing:
        case stripe_terminal.PaymentIntentStatus.requiresCapture:
          final ref = confirmedIntent.id.trim().isEmpty
              ? 'STRIPE-TAP-${DateTime.now().millisecondsSinceEpoch}'
              : confirmedIntent.id.trim();
          return _BoutikProcessedPayment(
            method: _BoutikPaymentMethod.card,
            amount: totalAmount,
            reference: ref,
          );
        case stripe_terminal.PaymentIntentStatus.canceled:
        case stripe_terminal.PaymentIntentStatus.requiresPaymentMethod:
        case stripe_terminal.PaymentIntentStatus.requiresAction:
        case stripe_terminal.PaymentIntentStatus.requiresConfirmation:
          return null;
      }
    } on TimeoutException {
      throw const _BoutikApiException(
        'Timed out while discovering Tap-to-Pay reader.',
      );
    } on stripe_terminal.TerminalException catch (err) {
      if (err.code == stripe_terminal.TerminalExceptionCode.canceled) {
        return null;
      }
      throw _BoutikApiException(_tapToPayErrorMessage(err));
    }
  }

  Future<void> _showPaymentProcessingDialog({
    required String title,
    required String message,
    Duration duration = const Duration(milliseconds: 1100),
  }) async {
    if (!mounted) return;
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return PopScope(
          canPop: false,
          child: AlertDialog(
            backgroundColor: ServiceMenuScreen.card,
            title: Text(
              title,
              style: const TextStyle(
                color: ServiceMenuScreen.ink,
                fontWeight: FontWeight.w900,
              ),
            ),
            content: Row(
              children: [
                const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.6,
                    color: ServiceMenuScreen.moncashOrange,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    message,
                    style: const TextStyle(
                      color: ServiceMenuScreen.muted,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
    await Future<void>.delayed(duration);
    if (!mounted) return;
    final navigator = Navigator.of(context, rootNavigator: true);
    if (navigator.canPop()) navigator.pop();
  }

  Future<double?> _promptCashReceived(double totalAmount) async {
    final controller = TextEditingController(
      text: totalAmount.toStringAsFixed(2),
    );
    String? errorText;
    final received = await showDialog<double>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return AlertDialog(
              backgroundColor: ServiceMenuScreen.card,
              title: const Text(
                'Cash Payment',
                style: TextStyle(color: ServiceMenuScreen.ink),
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Total to collect: ${_formatMoney(totalAmount)}',
                    style: const TextStyle(
                      color: ServiceMenuScreen.ink,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: controller,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: 'Cash received',
                      hintText: totalAmount.toStringAsFixed(2),
                      errorText: errorText,
                      filled: true,
                      fillColor: ServiceMenuScreen.card,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: ServiceMenuScreen.moncashOrange,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () {
                    final parsed = double.tryParse(
                      controller.text.trim().replaceAll(',', '.'),
                    );
                    if (parsed == null || parsed <= 0) {
                      setModalState(() => errorText = 'Enter a valid amount.');
                      return;
                    }
                    if (parsed + 0.0001 < totalAmount) {
                      setModalState(
                        () => errorText = 'Amount is less than total.',
                      );
                      return;
                    }
                    Navigator.pop(dialogContext, parsed);
                  },
                  child: const Text('Process Payment'),
                ),
              ],
            );
          },
        );
      },
    );
    controller.dispose();
    return received;
  }

  Future<_BoutikProcessedPayment?> _processPaymentBeforeConfirmation({
    required _BoutikPaymentMethod method,
    required double totalAmount,
  }) async {
    final reference =
        '${method.name.toUpperCase()}-${DateTime.now().millisecondsSinceEpoch}';
    switch (method) {
      case _BoutikPaymentMethod.cash:
        final received = await _promptCashReceived(totalAmount);
        if (received == null || !mounted) return null;
        await _showPaymentProcessingDialog(
          title: 'Processing Cash Payment',
          message: 'Recording cash payment...',
          duration: const Duration(milliseconds: 900),
        );
        return _BoutikProcessedPayment(
          method: method,
          amount: totalAmount,
          reference: reference,
          cashReceived: received,
          changeAmount: (received - totalAmount)
              .clamp(0, double.infinity)
              .toDouble(),
        );
      case _BoutikPaymentMethod.card:
        try {
          final tapPayment = await _runStripeTapToPayCardPayment(totalAmount);
          if (tapPayment != null) return tapPayment;
        } on _BoutikApiException catch (err) {
          _showSnack(err.message);
        }
        final allowFallback = await _confirmStripeCardFallback();
        if (!allowFallback) return null;
        final checkoutPayment = await _runStripeCheckoutCardPayment(
          totalAmount,
        );
        return checkoutPayment;
      case _BoutikPaymentMethod.mobile:
        final payment = await _runMoncashGatewayPayment(totalAmount);
        return payment;
    }
  }

  Future<bool> _confirmSaleAfterPayment(_BoutikProcessedPayment payment) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: ServiceMenuScreen.card,
          title: const Text(
            'Confirm Sale',
            style: TextStyle(color: ServiceMenuScreen.ink),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${payment.method.label} payment processed.',
                style: const TextStyle(
                  color: ServiceMenuScreen.ink,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Amount: ${_formatMoney(payment.amount)}',
                style: const TextStyle(
                  color: ServiceMenuScreen.muted,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (payment.cashReceived != null) ...[
                const SizedBox(height: 4),
                Text(
                  'Received: ${_formatMoney(payment.cashReceived!)}',
                  style: const TextStyle(
                    color: ServiceMenuScreen.muted,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Change: ${_formatMoney(payment.changeAmount)}',
                  style: const TextStyle(
                    color: ServiceMenuScreen.muted,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
              const SizedBox(height: 4),
              Text(
                'Reference: ${payment.reference}',
                style: const TextStyle(
                  color: ServiceMenuScreen.muted,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: ServiceMenuScreen.moncashOrange,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Confirm'),
            ),
          ],
        );
      },
    );
    return confirmed == true;
  }

  Future<void> _checkout() async {
    if (_isCheckoutProcessing) return;
    setState(() => _isCheckoutProcessing = true);
    try {
      if (!_isProfileGateSatisfied) {
        await _openBusinessProfile(required: true);
        if (!_isProfileGateSatisfied || !mounted) return;
      }

      if (_cart.isEmpty) {
        _showSnack('Ajoutez des produits avant la vente.');
        return;
      }

      // Pull latest admin fee/profile settings before checkout totals.
      await _loadProfileFromApi();
      await _loadCategoryFeesFromApi();

      final soldLines = _cart
          .map(
            (line) => _BoutikSaleLine(
              barcode: line.product.barcode,
              name: line.product.name,
              category: line.product.category,
              quantity: line.quantity,
              unitPrice: line.product.unitPrice,
            ),
          )
          .toList(growable: false);

      final paymentMethod = _selectedPaymentMethod;
      final subtotal = soldLines.fold<double>(
        0,
        (sum, line) => sum + line.total,
      );
      final taxAmount = 0.0;
      final posFeeAmount = _posFeeForSaleLines(soldLines);
      final usedCategoryFees =
          _categoryFeeModeEnabled && _categoryPosFeePercents.isNotEmpty;
      final totalAmount = subtotal + taxAmount + posFeeAmount;

      final payment = await _processPaymentBeforeConfirmation(
        method: paymentMethod,
        totalAmount: totalAmount,
      );
      if (payment == null || !mounted) {
        _showSnack('Payment cancelled.');
        return;
      }

      final confirmed = await _confirmSaleAfterPayment(payment);
      if (!confirmed || !mounted) {
        _showSnack('Sale confirmation cancelled.');
        return;
      }

      final ticketNumber = 'BTK-${++_ticketCounter}';
      final seller = widget.agentName.isEmpty
          ? widget.resellerId
          : widget.agentName;
      final saleDate = DateTime.now();

      final sale = _BoutikSaleRecord(
        id: ticketNumber,
        createdAt: saleDate,
        cashier: seller,
        paymentMethod: paymentMethod,
        lines: soldLines,
        taxAmount: taxAmount,
        posFeeAmount: posFeeAmount,
        posFeePercent: _effectivePosFeePercent,
        usedCategoryFees: usedCategoryFees,
      );

      setState(() {
        _history.insert(0, sale);
        _cart.clear();
        _ordersView = _BoutikOrdersView.history;
        _selectedTabIndex = 1;
      });

      unawaited(_persistHistoryToLocal());
      unawaited(_refreshMerchantSummary(silent: true));

      await showDialog<void>(
        context: context,
        builder: (dialogContext) {
          return AlertDialog(
            backgroundColor: ServiceMenuScreen.card,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
            title: const Row(
              children: [
                Icon(
                  Icons.verified_rounded,
                  color: ServiceMenuScreen.moncashOrange,
                ),
                SizedBox(width: 8),
                Text(
                  'Transaction réussie',
                  style: TextStyle(color: ServiceMenuScreen.ink),
                ),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Ticket ${sale.id}',
                  style: const TextStyle(
                    color: ServiceMenuScreen.ink,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  _formatDateTime(sale.createdAt),
                  style: const TextStyle(color: ServiceMenuScreen.muted),
                ),
                const SizedBox(height: 6),
                Text(
                  'Total ${_formatMoney(sale.total)}',
                  style: const TextStyle(
                    color: ServiceMenuScreen.moncashOrange,
                    fontWeight: FontWeight.w900,
                    fontSize: 18,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Payment ref ${payment.reference}',
                  style: const TextStyle(
                    color: ServiceMenuScreen.muted,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
                if (payment.cashReceived != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    'Change ${_formatMoney(payment.changeAmount)}',
                    style: const TextStyle(
                      color: ServiceMenuScreen.muted,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                ],
                const SizedBox(height: 4),
                Text(
                  sale.usedCategoryFees
                      ? 'Category POS fees: ${_formatMoney(sale.posFeeAmount)}'
                      : 'POS fee ${sale.posFeePercent.toStringAsFixed(2)}%: ${_formatMoney(sale.posFeeAmount)}',
                  style: const TextStyle(
                    color: ServiceMenuScreen.muted,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
            actions: [
              TextButton.icon(
                onPressed: () {
                  Navigator.pop(dialogContext);
                  _showReceiptDialog(sale);
                },
                icon: const Icon(Icons.receipt_long_rounded),
                label: const Text('Voir reçu'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(dialogContext),
                style: ElevatedButton.styleFrom(
                  backgroundColor: ServiceMenuScreen.moncashOrange,
                  foregroundColor: Colors.white,
                ),
                child: const Text('Terminer'),
              ),
            ],
          );
        },
      );
    } on _BoutikApiException catch (err) {
      _showSnack(err.message);
    } catch (_) {
      _showSnack('Payment failed. Please try again.');
    } finally {
      if (mounted) {
        setState(() => _isCheckoutProcessing = false);
      }
    }
  }

  Future<void> _showReceiptDialog(_BoutikSaleRecord sale) {
    return showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: ServiceMenuScreen.card,
          contentPadding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
          title: const Text(
            'Receipt',
            style: TextStyle(color: ServiceMenuScreen.ink),
          ),
          content: SizedBox(
            width: 360,
            child: SingleChildScrollView(
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: SelectableText(
                  _buildReceiptText(sale),
                  style: const TextStyle(
                    color: Color(0xFF111827),
                    fontFamily: 'monospace',
                    height: 1.35,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
          actions: [
            ElevatedButton(
              onPressed: () => Navigator.pop(dialogContext),
              style: ElevatedButton.styleFrom(
                backgroundColor: ServiceMenuScreen.moncashOrange,
                foregroundColor: Colors.white,
              ),
              child: const Text('Close'),
            ),
          ],
        );
      },
    );
  }

  String _receiptAlign(String left, String right, {int width = 34}) {
    if (left.length + right.length >= width) return '$left $right';
    final spaces = ' ' * (width - left.length - right.length);
    return '$left$spaces$right';
  }

  String _buildReceiptText(_BoutikSaleRecord sale) {
    final lines = <String>[];
    final business = _businessTitle.toUpperCase();
    lines.add(business);
    lines.add(_receiptAlign('DATE', _formatDateTime(sale.createdAt)));
    lines.add(_receiptAlign('TICKET', sale.id));
    lines.add(_receiptAlign('CASHIER', sale.cashier));
    lines.add(_receiptAlign('PAYMENT', sale.paymentMethod.label));
    lines.add('----------------------------------');

    for (final line in sale.lines) {
      lines.add(
        _receiptAlign(
          '${line.quantity}x ${line.name}',
          _formatMoney(line.total),
        ),
      );
    }

    lines.add('----------------------------------');
    lines.add(_receiptAlign('SUBTOTAL', _formatMoney(sale.subtotal)));
    lines.add(_receiptAlign('TAX', _formatMoney(sale.taxAmount)));
    lines.add(
      _receiptAlign(
        sale.usedCategoryFees
            ? 'POS FEE CATEGORY'
            : 'POS FEE ${sale.posFeePercent.toStringAsFixed(2)}%',
        _formatMoney(sale.posFeeAmount),
      ),
    );
    lines.add(_receiptAlign('TOTAL', _formatMoney(sale.total)));
    lines.add('----------------------------------');
    lines.add('THANK YOU FOR SHOPPING');
    lines.add('AT $business');
    return lines.join('\n');
  }

  List<String> _categories({bool includeAll = false}) {
    final categories = <String>{};
    for (final product in _catalog) {
      final value = product.category.trim();
      if (value.isEmpty) continue;
      categories.add(value);
    }
    final sorted = categories.toList()..sort((a, b) => a.compareTo(b));
    if (includeAll) {
      return <String>['All', ...sorted];
    }
    return sorted;
  }

  List<_BoutikProduct> _filteredSalesProducts() {
    final query = _salesSearchController.text.trim().toLowerCase();
    final selectedCategory = _salesCategory;

    final filtered = _catalog.where((product) {
      if (selectedCategory != 'All' && product.category != selectedCategory) {
        return false;
      }
      if (query.isEmpty) return true;
      final haystack = '${product.name} ${product.barcode} ${product.category}'
          .toLowerCase();
      return haystack.contains(query);
    }).toList();

    filtered.sort((a, b) => a.name.compareTo(b.name));
    return filtered;
  }

  List<_BoutikProduct> _filteredManageProducts() {
    final query = _manageSearchController.text.trim().toLowerCase();
    final filtered = _catalog.where((product) {
      if (query.isEmpty) return true;
      final haystack = '${product.name} ${product.barcode} ${product.category}'
          .toLowerCase();
      return haystack.contains(query);
    }).toList();
    filtered.sort((a, b) => a.name.compareTo(b.name));
    return filtered;
  }

  Widget _kpiCard({
    required String label,
    required String value,
    required IconData icon,
    Color color = ServiceMenuScreen.moncashOrange,
    VoidCallback? onTap,
  }) {
    final card = Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: ServiceMenuScreen.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: ServiceMenuScreen.stroke),
      ),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 18),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    color: ServiceMenuScreen.muted,
                    fontWeight: FontWeight.w700,
                    fontSize: 11,
                  ),
                ),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: ServiceMenuScreen.ink,
                    fontWeight: FontWeight.w900,
                    fontSize: 15,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    if (onTap == null) return card;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: card,
      ),
    );
  }

  Widget _salesTopSection() {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _kpiCard(
                label: 'Items In Cart',
                value: _itemCount.toString(),
                icon: Icons.shopping_basket_rounded,
                onTap: _openCurrentOrderTab,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _kpiCard(
                label: 'Current Total',
                value: _formatMoney(_grandTotal),
                icon: Icons.payments_rounded,
                onTap: () => unawaited(_handleCurrentTotalTap()),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _salesSearchController,
          style: const TextStyle(color: ServiceMenuScreen.ink),
          decoration: InputDecoration(
            hintText: 'Search products or barcode...',
            hintStyle: const TextStyle(color: ServiceMenuScreen.muted),
            prefixIcon: const Icon(
              Icons.search_rounded,
              color: ServiceMenuScreen.muted,
            ),
            suffixIcon: _salesSearchController.text.trim().isEmpty
                ? null
                : IconButton(
                    onPressed: () {
                      _salesSearchController.clear();
                      setState(() {});
                    },
                    icon: const Icon(
                      Icons.close_rounded,
                      color: ServiceMenuScreen.muted,
                    ),
                  ),
            filled: true,
            fillColor: ServiceMenuScreen.card,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: ServiceMenuScreen.stroke),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: ServiceMenuScreen.stroke),
            ),
          ),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 36,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: _categories(includeAll: true).length,
            separatorBuilder: (_, index) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final category = _categories(includeAll: true)[index];
              final selected = category == _salesCategory;
              return ChoiceChip(
                label: Text(category),
                selected: selected,
                labelStyle: TextStyle(
                  color: selected ? Colors.white : ServiceMenuScreen.muted,
                  fontWeight: FontWeight.w800,
                ),
                selectedColor: ServiceMenuScreen.moncashOrange,
                backgroundColor: ServiceMenuScreen.card,
                side: const BorderSide(color: ServiceMenuScreen.stroke),
                onSelected: (_) {
                  setState(() => _salesCategory = category);
                },
              );
            },
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _scanAndAddToOrder,
                style: OutlinedButton.styleFrom(
                  foregroundColor: ServiceMenuScreen.moncashOrange,
                  side: const BorderSide(
                    color: ServiceMenuScreen.moncashOrange,
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 11),
                ),
                icon: const Icon(Icons.qr_code_scanner_rounded),
                label: const Text(
                  'Scan To Add',
                  style: TextStyle(fontWeight: FontWeight.w900),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: ElevatedButton.icon(
                onPressed: () =>
                    _openAddBusinessProduct(addToCartAfterSave: false),
                style: ElevatedButton.styleFrom(
                  backgroundColor: ServiceMenuScreen.moncashOrange,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 11),
                ),
                icon: const Icon(Icons.add_box_rounded),
                label: const Text(
                  'Add Product',
                  style: TextStyle(fontWeight: FontWeight.w900),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _salesProductsGrid() {
    final products = _filteredSalesProducts();
    if (products.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: ServiceMenuScreen.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: ServiceMenuScreen.stroke),
        ),
        child: const Center(
          child: Text(
            'No products found for this filter.',
            style: TextStyle(
              color: ServiceMenuScreen.muted,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      );
    }

    return GridView.builder(
      itemCount: products.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
        childAspectRatio: 0.84,
      ),
      itemBuilder: (context, index) {
        final product = products[index];
        return Container(
          decoration: BoxDecoration(
            color: ServiceMenuScreen.card,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: ServiceMenuScreen.stroke),
          ),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _productImageThumb(product, size: 54),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: ServiceMenuScreen.moncashOrange.withValues(
                          alpha: 0.18,
                        ),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        product.category,
                        style: const TextStyle(
                          color: ServiceMenuScreen.moncashOrange,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  product.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: ServiceMenuScreen.ink,
                    fontWeight: FontWeight.w900,
                    height: 1.1,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  product.barcode,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: ServiceMenuScreen.muted,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
                Row(
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _formatMoney(product.unitPrice),
                          style: const TextStyle(
                            color: ServiceMenuScreen.ink,
                            fontWeight: FontWeight.w900,
                            fontSize: 16,
                          ),
                        ),
                        Text(
                          'Stock ${product.stockQty}',
                          style: const TextStyle(
                            color: ServiceMenuScreen.muted,
                            fontWeight: FontWeight.w700,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                    const Spacer(),
                    IconButton(
                      onPressed: () => unawaited(_addToCartGuarded(product)),
                      icon: const Icon(
                        Icons.add_circle_rounded,
                        color: ServiceMenuScreen.moncashOrange,
                        size: 28,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildSalesTab() {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
        child: Column(
          children: [
            _salesTopSection(),
            const SizedBox(height: 10),
            Expanded(child: _salesProductsGrid()),
          ],
        ),
      ),
    );
  }

  Widget _ordersToggle() {
    Widget button({
      required bool active,
      required String label,
      required VoidCallback onTap,
    }) {
      return Expanded(
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Container(
            height: 38,
            decoration: BoxDecoration(
              color: active
                  ? ServiceMenuScreen.moncashOrange.withValues(alpha: 0.16)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
            ),
            alignment: Alignment.center,
            child: Text(
              label,
              style: TextStyle(
                color: active
                    ? ServiceMenuScreen.moncashOrange
                    : ServiceMenuScreen.muted,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: ServiceMenuScreen.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: ServiceMenuScreen.stroke),
      ),
      child: Row(
        children: [
          button(
            active: _ordersView == _BoutikOrdersView.orders,
            label: 'Orders',
            onTap: () => setState(() => _ordersView = _BoutikOrdersView.orders),
          ),
          button(
            active: _ordersView == _BoutikOrdersView.history,
            label: 'History',
            onTap: () =>
                setState(() => _ordersView = _BoutikOrdersView.history),
          ),
        ],
      ),
    );
  }

  Widget _paymentMethodSelector() {
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: ServiceMenuScreen.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: ServiceMenuScreen.stroke),
      ),
      child: Row(
        children: _BoutikPaymentMethod.values
            .map((method) {
              final selected = _selectedPaymentMethod == method;
              return Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: _isCheckoutProcessing
                      ? null
                      : () => setState(() => _selectedPaymentMethod = method),
                  child: Container(
                    height: 38,
                    decoration: BoxDecoration(
                      color: selected
                          ? ServiceMenuScreen.moncashOrange.withValues(
                              alpha: 0.16,
                            )
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          method.icon,
                          color: selected
                              ? ServiceMenuScreen.moncashOrange
                              : ServiceMenuScreen.muted,
                          size: 17,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            method.label,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: selected
                                  ? ServiceMenuScreen.moncashOrange
                                  : ServiceMenuScreen.muted,
                              fontWeight: FontWeight.w900,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            })
            .toList(growable: false),
      ),
    );
  }

  Widget _currentOrderList() {
    if (_cart.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: ServiceMenuScreen.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: ServiceMenuScreen.stroke),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.shopping_cart_checkout_rounded,
              color: ServiceMenuScreen.muted,
              size: 34,
            ),
            const SizedBox(height: 8),
            const Text(
              'No item in current order.',
              style: TextStyle(
                color: ServiceMenuScreen.muted,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 10),
            ElevatedButton.icon(
              onPressed: _scanAndAddToOrder,
              style: ElevatedButton.styleFrom(
                backgroundColor: ServiceMenuScreen.moncashOrange,
                foregroundColor: Colors.white,
              ),
              icon: const Icon(Icons.qr_code_scanner_rounded),
              label: const Text('Scan Product'),
            ),
          ],
        ),
      );
    }

    return ListView.separated(
      itemCount: _cart.length,
      separatorBuilder: (_, index) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final line = _cart[index];
        return Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: ServiceMenuScreen.card,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: ServiceMenuScreen.stroke),
          ),
          child: Row(
            children: [
              _productImageThumb(line.product, size: 44),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      line.product.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: ServiceMenuScreen.ink,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${line.product.category} • ${line.product.barcode}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: ServiceMenuScreen.muted,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _formatMoney(line.totalPrice),
                      style: const TextStyle(
                        color: ServiceMenuScreen.moncashOrange,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ),
              Row(
                children: [
                  IconButton(
                    onPressed: () => _changeQuantity(line, -1),
                    icon: const Icon(
                      Icons.remove_circle_outline_rounded,
                      color: ServiceMenuScreen.muted,
                    ),
                  ),
                  Text(
                    '${line.quantity}',
                    style: const TextStyle(
                      color: ServiceMenuScreen.ink,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  IconButton(
                    onPressed: () => _changeQuantity(line, 1),
                    icon: const Icon(
                      Icons.add_circle_outline_rounded,
                      color: ServiceMenuScreen.moncashOrange,
                    ),
                  ),
                  IconButton(
                    onPressed: () => _removeLine(line),
                    tooltip: 'Remove item',
                    icon: const Icon(
                      Icons.delete_outline_rounded,
                      color: Color(0xFFEF4444),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _checkoutBar() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: ServiceMenuScreen.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: ServiceMenuScreen.stroke),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Total',
                  style: TextStyle(
                    color: ServiceMenuScreen.muted,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  _formatMoney(_grandTotal),
                  style: const TextStyle(
                    color: ServiceMenuScreen.ink,
                    fontWeight: FontWeight.w900,
                    fontSize: 21,
                  ),
                ),
                Text(
                  'Incl. $_posFeeLabel',
                  style: const TextStyle(
                    color: ServiceMenuScreen.muted,
                    fontWeight: FontWeight.w700,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          ElevatedButton.icon(
            onPressed: (_cart.isEmpty || _isCheckoutProcessing)
                ? null
                : _checkout,
            style: ElevatedButton.styleFrom(
              backgroundColor: ServiceMenuScreen.moncashOrange,
              foregroundColor: Colors.white,
              disabledBackgroundColor: const Color(0xFF374151),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            ),
            icon: _isCheckoutProcessing
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.arrow_forward_rounded),
            label: Text(
              _isCheckoutProcessing ? 'Processing...' : 'Checkout',
              style: const TextStyle(fontWeight: FontWeight.w900),
            ),
          ),
        ],
      ),
    );
  }

  Widget _historyList() {
    if (_history.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: ServiceMenuScreen.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: ServiceMenuScreen.stroke),
        ),
        child: const Center(
          child: Text(
            'No transaction history yet.',
            style: TextStyle(
              color: ServiceMenuScreen.muted,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      );
    }

    return ListView.separated(
      itemCount: _history.length,
      separatorBuilder: (_, index) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final sale = _history[index];
        return InkWell(
          onTap: () => _showReceiptDialog(sale),
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: ServiceMenuScreen.card,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: ServiceMenuScreen.stroke),
            ),
            child: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: ServiceMenuScreen.moncashOrange.withValues(
                      alpha: 0.18,
                    ),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.receipt_long_rounded,
                    color: ServiceMenuScreen.moncashOrange,
                    size: 18,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        sale.id,
                        style: const TextStyle(
                          color: ServiceMenuScreen.ink,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${_formatDateTime(sale.createdAt)} • ${sale.lines.length} items',
                        style: const TextStyle(
                          color: ServiceMenuScreen.muted,
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        sale.paymentMethod.label,
                        style: const TextStyle(
                          color: ServiceMenuScreen.muted,
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  _formatMoney(sale.total),
                  style: const TextStyle(
                    color: ServiceMenuScreen.moncashOrange,
                    fontWeight: FontWeight.w900,
                    fontSize: 16,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildOrdersTab() {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
        child: Column(
          children: [
            _ordersToggle(),
            const SizedBox(height: 10),
            if (_ordersView == _BoutikOrdersView.history)
              Expanded(child: _historyList())
            else
              Expanded(
                child: Column(
                  children: [
                    Expanded(child: _currentOrderList()),
                    const SizedBox(height: 10),
                    _paymentMethodSelector(),
                    const SizedBox(height: 10),
                    _checkoutBar(),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _manageToggle() {
    Widget button({
      required bool active,
      required String label,
      required VoidCallback onTap,
    }) {
      return Expanded(
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Container(
            height: 38,
            decoration: BoxDecoration(
              color: active
                  ? ServiceMenuScreen.moncashOrange.withValues(alpha: 0.16)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
            ),
            alignment: Alignment.center,
            child: Text(
              label,
              style: TextStyle(
                color: active
                    ? ServiceMenuScreen.moncashOrange
                    : ServiceMenuScreen.muted,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: ServiceMenuScreen.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: ServiceMenuScreen.stroke),
      ),
      child: Row(
        children: [
          button(
            active: _manageView == _BoutikManageView.products,
            label: 'Products',
            onTap: () =>
                setState(() => _manageView = _BoutikManageView.products),
          ),
          button(
            active: _manageView == _BoutikManageView.categories,
            label: 'Categories',
            onTap: () =>
                setState(() => _manageView = _BoutikManageView.categories),
          ),
        ],
      ),
    );
  }

  Widget _manageProductsList() {
    final products = _filteredManageProducts();
    if (products.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: ServiceMenuScreen.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: ServiceMenuScreen.stroke),
        ),
        child: const Text(
          'No product in this list.',
          style: TextStyle(
            color: ServiceMenuScreen.muted,
            fontWeight: FontWeight.w800,
          ),
        ),
      );
    }

    return ListView.separated(
      itemCount: products.length,
      separatorBuilder: (_, index) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final product = products[index];
        return Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: ServiceMenuScreen.card,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: ServiceMenuScreen.stroke),
          ),
          child: Row(
            children: [
              _productImageThumb(product, size: 44),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      product.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: ServiceMenuScreen.ink,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${product.category} • ${product.barcode}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: ServiceMenuScreen.muted,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      _formatMoney(product.unitPrice),
                      style: const TextStyle(
                        color: ServiceMenuScreen.moncashOrange,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Edit',
                onPressed: () => _openAddBusinessProduct(editing: product),
                icon: const Icon(
                  Icons.edit_rounded,
                  color: ServiceMenuScreen.muted,
                ),
              ),
              IconButton(
                tooltip: 'Delete',
                onPressed: () => _deleteProduct(product),
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  color: Color(0xFFEF4444),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _manageCategoriesList() {
    final counts = <String, int>{};
    for (final product in _catalog) {
      counts.update(product.category, (value) => value + 1, ifAbsent: () => 1);
    }

    final categories = counts.keys.toList()..sort((a, b) => a.compareTo(b));

    if (categories.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: ServiceMenuScreen.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: ServiceMenuScreen.stroke),
        ),
        child: const Text(
          'No categories yet.',
          style: TextStyle(
            color: ServiceMenuScreen.muted,
            fontWeight: FontWeight.w800,
          ),
        ),
      );
    }

    return ListView.separated(
      itemCount: categories.length,
      separatorBuilder: (_, index) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final category = categories[index];
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(
            color: ServiceMenuScreen.card,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: ServiceMenuScreen.stroke),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.category_rounded,
                color: ServiceMenuScreen.moncashOrange,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  category,
                  style: const TextStyle(
                    color: ServiceMenuScreen.ink,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              Text(
                '${counts[category]} product(s)',
                style: const TextStyle(
                  color: ServiceMenuScreen.muted,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildManageTab() {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _manageSearchController,
                    style: const TextStyle(color: ServiceMenuScreen.ink),
                    decoration: InputDecoration(
                      hintText: 'Search product or barcode...',
                      hintStyle: const TextStyle(
                        color: ServiceMenuScreen.muted,
                      ),
                      prefixIcon: const Icon(
                        Icons.search_rounded,
                        color: ServiceMenuScreen.muted,
                      ),
                      suffixIcon: _manageSearchController.text.trim().isEmpty
                          ? null
                          : IconButton(
                              onPressed: () {
                                _manageSearchController.clear();
                                setState(() {});
                              },
                              icon: const Icon(
                                Icons.close_rounded,
                                color: ServiceMenuScreen.muted,
                              ),
                            ),
                      filled: true,
                      fillColor: ServiceMenuScreen.card,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(
                          color: ServiceMenuScreen.stroke,
                        ),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(
                          color: ServiceMenuScreen.stroke,
                        ),
                      ),
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: () => _openAddBusinessProduct(),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: ServiceMenuScreen.moncashOrange,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 14,
                    ),
                  ),
                  child: const Icon(Icons.add_rounded),
                ),
              ],
            ),
            const SizedBox(height: 10),
            _manageToggle(),
            const SizedBox(height: 10),
            Expanded(
              child: _manageView == _BoutikManageView.products
                  ? _manageProductsList()
                  : _manageCategoriesList(),
            ),
          ],
        ),
      ),
    );
  }

  double get _historyTotalRevenue =>
      _history.fold<double>(0, (sum, sale) => sum + sale.total);

  double get _historyAverageTicket {
    if (_history.isEmpty) return 0;
    return _historyTotalRevenue / _history.length;
  }

  int get _historyTotalItems {
    var total = 0;
    for (final sale in _history) {
      for (final line in sale.lines) {
        total += line.quantity;
      }
    }
    return total;
  }

  List<_BoutikDailyRevenue> _lastDailyRevenue({int days = 7}) {
    final now = DateTime.now();
    final start = DateUtils.dateOnly(now.subtract(Duration(days: days - 1)));
    final byDay = <DateTime, double>{};

    for (var i = 0; i < days; i++) {
      final day = DateUtils.dateOnly(start.add(Duration(days: i)));
      byDay[day] = 0;
    }

    for (final sale in _history) {
      final day = DateUtils.dateOnly(sale.createdAt);
      if (day.isBefore(start)) continue;
      if (!byDay.containsKey(day)) continue;
      byDay.update(day, (value) => value + sale.total);
    }

    final entries = byDay.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    return entries
        .map((entry) => _BoutikDailyRevenue(day: entry.key, total: entry.value))
        .toList(growable: false);
  }

  List<_BoutikTopProduct> _topProducts({int limit = 4}) {
    final byBarcode = <String, _BoutikTopProduct>{};

    for (final sale in _history) {
      for (final line in sale.lines) {
        final existing = byBarcode[line.barcode];
        if (existing == null) {
          byBarcode[line.barcode] = _BoutikTopProduct(
            name: line.name,
            quantity: line.quantity,
            revenue: line.total,
          );
          continue;
        }
        byBarcode[line.barcode] = _BoutikTopProduct(
          name: existing.name,
          quantity: existing.quantity + line.quantity,
          revenue: existing.revenue + line.total,
        );
      }
    }

    final list = byBarcode.values.toList()
      ..sort((a, b) => b.quantity.compareTo(a.quantity));
    if (list.length <= limit) return list;
    return list.sublist(0, limit);
  }

  List<MerchantBreakdownItem> _topCategoriesForAi({int limit = 5}) {
    final byCategory = <String, MerchantBreakdownItem>{};

    for (final sale in _history) {
      for (final line in sale.lines) {
        final key = line.category.trim().isEmpty ? 'General' : line.category;
        final existing = byCategory[key];
        if (existing == null) {
          byCategory[key] = MerchantBreakdownItem(
            name: key,
            quantity: line.quantity,
            revenue: line.total,
          );
          continue;
        }
        byCategory[key] = MerchantBreakdownItem(
          name: existing.name,
          quantity: existing.quantity + line.quantity,
          revenue: existing.revenue + line.total,
        );
      }
    }

    final items = byCategory.values.toList()
      ..sort((a, b) {
        final revenueCompare = b.revenue.compareTo(a.revenue);
        if (revenueCompare != 0) return revenueCompare;
        return b.quantity.compareTo(a.quantity);
      });
    if (items.length <= limit) return items;
    return items.sublist(0, limit);
  }

  Map<String, int> _paymentMethodCounts() {
    final counts = <String, int>{};
    for (final sale in _history) {
      counts.update(
        sale.paymentMethod.label,
        (value) => value + 1,
        ifAbsent: () => 1,
      );
    }
    return counts;
  }

  List<MerchantDailySnapshot> _lastDailySnapshotsForAi({int days = 7}) {
    final now = DateTime.now();
    final start = DateUtils.dateOnly(now.subtract(Duration(days: days - 1)));
    final byDay = <DateTime, MerchantDailySnapshot>{};

    for (var i = 0; i < days; i++) {
      final day = DateUtils.dateOnly(start.add(Duration(days: i)));
      byDay[day] = MerchantDailySnapshot(
        date: _formatDate(day),
        orders: 0,
        revenue: 0,
      );
    }

    for (final sale in _history) {
      final day = DateUtils.dateOnly(sale.createdAt);
      final current = byDay[day];
      if (current == null) continue;
      byDay[day] = MerchantDailySnapshot(
        date: current.date,
        orders: current.orders + 1,
        revenue: current.revenue + sale.total,
      );
    }

    final entries = byDay.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    return entries.map((entry) => entry.value).toList(growable: false);
  }

  MerchantSummarySnapshot _buildMerchantSummarySnapshot() {
    return MerchantSummarySnapshot(
      merchantId: widget.resellerId,
      merchantName: _businessTitle,
      businessCategory: (_businessCategory ?? '').trim(),
      currency: 'USD',
      totalOrders: _history.length,
      totalItems: _historyTotalItems,
      totalRevenue: _historyTotalRevenue,
      averageTicket: _historyAverageTicket,
      paymentMethodCounts: _paymentMethodCounts(),
      topCategories: _topCategoriesForAi(),
      topProducts: _topProducts(limit: 5)
          .map(
            (item) => MerchantBreakdownItem(
              name: item.name,
              quantity: item.quantity,
              revenue: item.revenue,
            ),
          )
          .toList(growable: false),
      last7Days: _lastDailySnapshotsForAi(),
      generatedAt: DateTime.now(),
    );
  }

  String _merchantAiText({
    required String en,
    required String fr,
    required String ht,
  }) {
    switch (_merchantAiLanguage) {
      case SezaAiLanguage.fr:
        return fr;
      case SezaAiLanguage.ht:
        return ht;
      case SezaAiLanguage.en:
        return en;
    }
  }

  Widget _xsezaQuickActionCard({
    required String label,
    required IconData icon,
    required VoidCallback? onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Ink(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFF0B1220),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFF3B2D1E)),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFFF97316).withValues(alpha: 0.08),
              blurRadius: 10,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: const Color(0xFF0F172A),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: ServiceMenuScreen.moncashOrange),
              ),
              child: Icon(
                icon,
                color: ServiceMenuScreen.moncashOrange,
                size: 18,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: ServiceMenuScreen.ink,
                  fontWeight: FontWeight.w700,
                  height: 1.25,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _xsezaBigMicButton({
    required bool isListening,
    required VoidCallback? onTap,
  }) {
    final ringOpacity = isListening ? 0.3 : 0.0;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Ink(
        width: 78,
        height: 78,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: const LinearGradient(
            colors: [
              Color(0xFFFBBF24),
              Color(0xFFF97316),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFFF97316).withValues(alpha: 0.4),
              blurRadius: 22,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              width: isListening ? 72 : 0,
              height: isListening ? 72 : 0,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.transparent,
                border: Border.all(
                  color:
                      const Color(0xFFFBBF24).withValues(alpha: ringOpacity),
                  width: 2,
                ),
              ),
            ),
            Icon(
              isListening ? Icons.stop_rounded : Icons.mic_rounded,
              color: const Color(0xFF111827),
              size: 36,
            ),
          ],
        ),
      ),
    );
  }

  List<String> _defaultAskSezaSuggestionsFor(SezaAiLanguage language) {
    switch (language) {
      case SezaAiLanguage.fr:
        return const <String>[
          'Combien j’ai vendu aujourd’hui ?',
          'Que faut-il reapprovisionner ?',
          'Quelle categorie est la plus forte ?',
        ];
      case SezaAiLanguage.ht:
        return const <String>[
          'Konbyen mwen vann jodi a?',
          'Kisa mwen dwe restoke?',
          'Ki kategori ki pi fo?',
        ];
      case SezaAiLanguage.en:
        return const <String>[
          'How much did I sell today?',
          'What should I restock next?',
          'Which category is strongest?',
        ];
    }
  }

  String _askSezaIntroText() {
    if (_history.isEmpty) {
      return _merchantAiText(
        en: 'Ask XSeza AI is ready. Once you complete sales, I can answer questions about revenue, top categories, restock, and payment mix.',
        fr: 'Ask XSeza AI est pret. Une fois quelques ventes terminees, je peux repondre sur le revenu, les categories fortes, le reapprovisionnement et le mix de paiement.',
        ht: 'Ask XSeza AI pare. Le ou fini kek lavant, mwen ka reponn kestyon sou revni, kategori ki pi fo yo, restock ak melanj peman an.',
      );
    }
    if (_merchantSummary != null) {
      return _merchantAiText(
        en: 'Ask me about today\'s sales, top products, strongest categories, or what you should restock next.',
        fr: 'Demandez-moi les ventes du jour, les meilleurs produits, les categories fortes ou quoi reapprovisionner ensuite.',
        ht: 'Poze m kestyon sou lavant jodi a, pi bon pwodwi yo, kategori ki pi fo yo oswa sa pou restoke apre.',
      );
    }
    return _merchantAiText(
      en: 'Ask me anything about this POS history and I will use your local merchant data.',
      fr: 'Posez-moi vos questions sur cet historique POS et j utiliserai vos donnees marchandes locales.',
      ht: 'Poze m kestyon sou istwa POS sa a epi m ap itilize done machann lokal ou yo.',
    );
  }

  void _updateAskSezaIntroIfSeedOnly() {
    if (_askSezaMessages.length != 1) return;
    final first = _askSezaMessages.first;
    if (first.role != MerchantChatRole.assistant) return;
    _askSezaMessages[0] = MerchantChatMessage(
      role: MerchantChatRole.assistant,
      text: _askSezaIntroText(),
      createdAt: first.createdAt,
    );
  }

  void _setMerchantAiLanguage(
    SezaAiLanguage language, {
    bool refreshSummary = false,
  }) {
    if (_merchantAiLanguage == language || !mounted) return;
    setState(() {
      _merchantAiLanguage = language;
      _askSezaSuggestions = _defaultAskSezaSuggestionsFor(language);
      _updateAskSezaIntroIfSeedOnly();
    });
    if (refreshSummary && _history.isNotEmpty) {
      unawaited(_refreshMerchantSummary(silent: true));
    }
  }

  Widget _merchantAiLanguageSelector({
    required ValueChanged<SezaAiLanguage> onSelected,
  }) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: SezaAiLanguage.sezaSupportOrder
            .map(
              (language) => Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(language.label),
                  selected: _merchantAiLanguage == language,
                  labelStyle: TextStyle(
                    color: _merchantAiLanguage == language
                        ? Colors.white
                        : ServiceMenuScreen.ink,
                    fontWeight: FontWeight.w700,
                  ),
                  selectedColor: ServiceMenuScreen.moncashOrange,
                  backgroundColor: const Color(0xFF0F172A),
                  side: const BorderSide(color: ServiceMenuScreen.stroke),
                  onSelected: (_) => onSelected(language),
                ),
              ),
            )
            .toList(growable: false),
      ),
    );
  }

  Future<void> _refreshMerchantSummary({bool silent = false}) async {
    if (_merchantSummaryLoading) return;
    if (_history.isEmpty) {
      if (!mounted) return;
      setState(() {
        _merchantSummary = null;
        _merchantSummaryLoading = false;
      });
      unawaited(_clearMerchantSummaryFromLocal());
      return;
    }

    if (mounted) {
      setState(() => _merchantSummaryLoading = true);
    }

    final summary = await _merchantAiService.summarize(
      _buildMerchantSummarySnapshot(),
      preferredLanguage: _merchantAiLanguage,
    );

    if (!mounted) return;
    setState(() {
      _merchantSummary = summary;
      _merchantSummaryLoading = false;
    });
    unawaited(_persistMerchantSummaryToLocal());

    if (!silent &&
        !summary.isAiGenerated &&
        !_merchantAiService.isConfigured &&
        mounted) {
      _showSnack(
        'AI not configured. Showing local merchant insights until your env is set.',
      );
    }
  }

  void _seedAskSezaConversation() {
    if (_askSezaMessages.isNotEmpty) return;
    _askSezaMessages.add(
      MerchantChatMessage(
        role: MerchantChatRole.assistant,
        text: _askSezaIntroText(),
        createdAt: DateTime.now(),
      ),
    );
    unawaited(_persistAskSezaToLocal());
  }

  Future<void> _sendAskSezaQuestion({
    required String question,
    required StateSetter setSheetState,
    required bool Function() isSheetActive,
    required VoidCallback scrollToEnd,
  }) async {
    final cleanQuestion = question.trim();
    if (cleanQuestion.isEmpty || _askSezaSending) return;

    final userMessage = MerchantChatMessage(
      role: MerchantChatRole.user,
      text: cleanQuestion,
      createdAt: DateTime.now(),
    );

    setState(() {
      _askSezaSending = true;
      _askSezaMessages.add(userMessage);
    });
    unawaited(_persistAskSezaToLocal());
    if (isSheetActive()) setSheetState(() {});
    scrollToEnd();

    final reply = await _merchantAiService.ask(
      snapshot: _buildMerchantSummarySnapshot(),
      question: cleanQuestion,
      history: List<MerchantChatMessage>.from(_askSezaMessages),
      preferredLanguage: _merchantAiLanguage,
    );

    if (!mounted) return;

    setState(() {
      _askSezaSending = false;
      _askSezaMessages.add(
        MerchantChatMessage(
          role: MerchantChatRole.assistant,
          text: reply.answer,
          createdAt: reply.generatedAt,
        ),
      );
      if (reply.followUps.isNotEmpty) {
        _askSezaSuggestions = reply.followUps;
      }
    });
    unawaited(_persistAskSezaToLocal());

    if (!isSheetActive()) return;
    setSheetState(() {});
    scrollToEnd();
  }

  Widget _askSezaMessageBubble(MerchantChatMessage message) {
    final isUser = message.role == MerchantChatRole.user;
    final bubbleColor = isUser
        ? ServiceMenuScreen.moncashOrange
        : const Color(0xFF0F172A);
    final textColor = isUser ? Colors.white : ServiceMenuScreen.ink;

    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 320),
        child: Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: bubbleColor,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(14),
              topRight: const Radius.circular(14),
              bottomLeft: Radius.circular(isUser ? 14 : 4),
              bottomRight: Radius.circular(isUser ? 4 : 14),
            ),
            border: isUser ? null : Border.all(color: ServiceMenuScreen.stroke),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                message.text,
                style: TextStyle(
                  color: textColor,
                  fontWeight: FontWeight.w700,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                _formatTime(message.createdAt),
                style: TextStyle(
                  color: isUser
                      ? Colors.white.withValues(alpha: 0.78)
                      : ServiceMenuScreen.muted,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openAskSezaAi() async {
    _seedAskSezaConversation();
    final controller = TextEditingController();
    final scrollController = ScrollController();
    final speech = stt.SpeechToText();
    var speechReady = false;
    var speechInitializing = false;
    var isListening = false;
    var transcript = '';
    var soundLevel = 0.0;
    String? speechLocaleId;
    var sheetActive = true;

    void scrollToEnd() {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!sheetActive || !scrollController.hasClients) return;
        scrollController.animateTo(
          scrollController.position.maxScrollExtent + 80,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
        );
      });
    }

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) {
        scrollToEnd();
        return StatefulBuilder(
          builder: (modalContext, setSheetState) {
            bool isSheetReady() =>
                sheetActive && mounted && modalContext.mounted;

            String assistantStatusText() => _merchantAiText(
                  en: 'Virtual agent online!',
                  fr: 'Agent virtuel en service!',
                  ht: 'Ajan Vityel nan sevis!',
                );

            String listeningLabelText() {
              if (isListening) {
                return _merchantAiText(
                  en: 'Listening...',
                  fr: 'Je suis a l\'ecoute...',
                  ht: 'M ap koute...',
                );
              }
              return _merchantAiText(
                en: 'Tap the mic to speak.',
                fr: 'Appuyez sur le micro pour parler.',
                ht: 'Peze mikwo a pou pale.',
              );
            }

            String sayPrefixText() => _merchantAiText(
                  en: 'Say',
                  fr: 'Dites',
                  ht: 'Di',
                );

            String sayExampleText() =>
                _askSezaSuggestions.isNotEmpty ? _askSezaSuggestions.first : '';

            String latestAssistantMessage() {
              for (var i = _askSezaMessages.length - 1; i >= 0; i--) {
                final message = _askSezaMessages[i];
                if (message.role == MerchantChatRole.assistant) {
                  return message.text;
                }
              }
              return _askSezaIntroText();
            }

            Future<void> submit([String? seed]) async {
              final text = (seed ?? controller.text).trim();
              if (text.isEmpty || _askSezaSending) return;
              if (seed == null) controller.clear();
              FocusScope.of(modalContext).unfocus();
              if (speechReady) {
                await speech.stop();
              }
              if (isSheetReady()) {
                setSheetState(() {
                  isListening = false;
                  transcript = '';
                  soundLevel = 0.0;
                });
              }
              await _sendAskSezaQuestion(
                question: text,
                setSheetState: setSheetState,
                isSheetActive: isSheetReady,
                scrollToEnd: scrollToEnd,
              );
            }

            Future<bool> ensureMicPermission() async {
              final micStatus = await Permission.microphone.request();
              if (!micStatus.isGranted) {
                _showSnack(
                  _merchantAiText(
                    en: 'Microphone permission is required.',
                    fr: 'Autorisation micro requise.',
                    ht: 'Nou bezwen otorizasyon mikwo.',
                  ),
                );
                if (micStatus.isPermanentlyDenied) {
                  unawaited(openAppSettings());
                }
                return false;
              }

              final speechStatus = await Permission.speech.request();
              if (speechStatus.isDenied || speechStatus.isPermanentlyDenied) {
                _showSnack(
                  _merchantAiText(
                    en: 'Speech permission is required.',
                    fr: 'Autorisation reconnaissance vocale requise.',
                    ht: 'Nou bezwen otorizasyon rekonesans vwa.',
                  ),
                );
                if (speechStatus.isPermanentlyDenied) {
                  unawaited(openAppSettings());
                }
              }
              return true;
            }

            stt.LocaleName? findLocale(
              List<stt.LocaleName> locales,
              String prefix,
            ) {
              final lowered = prefix.toLowerCase();
              for (final locale in locales) {
                if (locale.localeId.toLowerCase().startsWith(lowered)) {
                  return locale;
                }
              }
              return null;
            }

            Future<String?> resolveSpeechLocale() async {
              final locales = await speech.locales();
              stt.LocaleName? match;
              switch (_merchantAiLanguage) {
                case SezaAiLanguage.fr:
                  match = findLocale(locales, 'fr');
                  break;
                case SezaAiLanguage.ht:
                  match = findLocale(locales, 'ht') ??
                      findLocale(locales, 'fr') ??
                      findLocale(locales, 'en');
                  break;
                case SezaAiLanguage.en:
                  match = findLocale(locales, 'en');
                  break;
              }
              return match?.localeId;
            }

            Future<void> stopListening({bool shouldSubmit = true}) async {
              if (!isListening && transcript.trim().isEmpty) return;
              final finalText = transcript.trim();
              if (speechReady) {
                await speech.stop();
              }
              if (!isSheetReady()) return;
              setSheetState(() {
                isListening = false;
                transcript = '';
                soundLevel = 0.0;
              });
              if (shouldSubmit && finalText.isNotEmpty) {
                await submit(finalText);
              }
            }

            Future<bool> ensureSpeechReady() async {
              if (speechReady) return true;
              if (speechInitializing) return false;
              speechInitializing = true;

              final micOk = await ensureMicPermission();
              if (!micOk) {
                speechInitializing = false;
                return false;
              }

              final available = await speech.initialize(
                onStatus: (status) {
                  if (!isSheetReady()) return;
                  if (status == 'done' || status == 'notListening') {
                    if (isListening) {
                      unawaited(stopListening(shouldSubmit: true));
                    }
                  }
                },
                onError: (error) {
                  if (!isSheetReady()) return;
                  setSheetState(() => isListening = false);
                  _showSnack(
                    _merchantAiText(
                      en: 'Speech recognition error.',
                      fr: 'Erreur de reconnaissance vocale.',
                      ht: 'Ere rekonesans vwa.',
                    ),
                  );
                },
                debugLogging: false,
              );
              speechReady = available;
              speechInitializing = false;
              if (!available) {
                _showSnack(
                  _merchantAiText(
                    en: 'Speech recognition is not available.',
                    fr: 'Reconnaissance vocale indisponible.',
                    ht: 'Vwa pa disponib sou aparey sa.',
                  ),
                );
                return false;
              }
              speechLocaleId = await resolveSpeechLocale();
              return true;
            }

            Future<void> startListening() async {
              final ready = await ensureSpeechReady();
              if (!ready || !isSheetReady()) return;
              speechLocaleId ??= await resolveSpeechLocale();
              if (!isSheetReady()) return;
              setSheetState(() {
                isListening = true;
                transcript = '';
                soundLevel = 0.0;
              });
              await speech.listen(
                onResult: (result) {
                  if (!isSheetReady()) return;
                  setSheetState(() {
                    isListening = true;
                    transcript = result.recognizedWords;
                  });
                  if (result.finalResult) {
                    unawaited(stopListening(shouldSubmit: true));
                  }
                },
                onSoundLevelChange: (level) {
                  if (!isSheetReady()) return;
                  final normalized = (level + 50) / 50;
                  setSheetState(() {
                    soundLevel = normalized.clamp(0.0, 1.0);
                  });
                },
                localeId: speechLocaleId,
                listenMode: stt.ListenMode.dictation,
                partialResults: true,
                cancelOnError: true,
                listenFor: const Duration(seconds: 25),
                pauseFor: const Duration(seconds: 3),
              );
            }

            final quickActions =
                _askSezaSuggestions.take(4).toList(growable: false);
            final sayExample = sayExampleText();
            final statusBody = transcript.trim().isNotEmpty
                ? transcript.trim()
                : latestAssistantMessage();

            return FractionallySizedBox(
              heightFactor: 0.9,
              child: Container(
                decoration: const BoxDecoration(
                  color: ServiceMenuScreen.bg,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                ),
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      14,
                      12,
                      14,
                      14 + MediaQuery.viewInsetsOf(modalContext).bottom,
                    ),
                    child: Column(
                      children: [
                        Container(
                          width: 44,
                          height: 5,
                          decoration: BoxDecoration(
                            color: ServiceMenuScreen.stroke,
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Container(
                              width: 46,
                              height: 46,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: const LinearGradient(
                                  colors: [
                                    Color(0xFFFBBF24),
                                    Color(0xFFF97316),
                                  ],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(3),
                                child: CircleAvatar(
                                  backgroundColor: const Color(0xFF0F172A),
                                  backgroundImage:
                                      const AssetImage(_agentAvatarAsset),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'XSeza',
                                    style: TextStyle(
                                      color: ServiceMenuScreen.moncashOrange,
                                      fontWeight: FontWeight.w900,
                                      fontSize: 18,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    _merchantAiText(
                                      en: 'Ask about your POS.',
                                      fr: 'Posez vos questions sur votre POS.',
                                      ht: 'Poze kestyon sou POS ou.',
                                    ),
                                    style: const TextStyle(
                                      color: ServiceMenuScreen.muted,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              onPressed: () {
                                sheetActive = false;
                                unawaited(speech.cancel());
                                Navigator.of(modalContext).pop();
                              },
                              icon: const Icon(
                                Icons.close_rounded,
                                color: ServiceMenuScreen.muted,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        _merchantAiLanguageSelector(
                          onSelected: (language) {
                            _setMerchantAiLanguage(language);
                            if (sheetActive) {
                              setSheetState(() {});
                            }
                            if (speechReady) {
                              unawaited(resolveSpeechLocale()
                                  .then((value) => speechLocaleId = value));
                            }
                          },
                        ),
                        const SizedBox(height: 12),
                        Expanded(
                          child: SingleChildScrollView(
                            controller: scrollController,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(16),
                                  decoration: BoxDecoration(
                                    color: ServiceMenuScreen.card,
                                    borderRadius: BorderRadius.circular(18),
                                    border: Border.all(
                                      color: ServiceMenuScreen.stroke,
                                    ),
                                    gradient: const LinearGradient(
                                      colors: [
                                        Color(0xFF0B1329),
                                        Color(0xFF121A33),
                                      ],
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 8,
                                        ),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF101B37),
                                          borderRadius:
                                              BorderRadius.circular(12),
                                          border: Border.all(
                                            color: ServiceMenuScreen.stroke,
                                          ),
                                        ),
                                        child: Row(
                                          children: [
                                            Container(
                                              width: 8,
                                              height: 8,
                                              decoration: const BoxDecoration(
                                                color: Color(0xFF22C55E),
                                                shape: BoxShape.circle,
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Text(
                                              assistantStatusText(),
                                              style: const TextStyle(
                                                color: ServiceMenuScreen.ink,
                                                fontWeight: FontWeight.w800,
                                                fontSize: 12,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(height: 12),
                                      Row(
                                        children: [
                                          const Icon(
                                            Icons.graphic_eq_rounded,
                                            size: 18,
                                            color: Color(0xFF60A5FA),
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              listeningLabelText(),
                                              style: const TextStyle(
                                                color: ServiceMenuScreen.ink,
                                                fontWeight: FontWeight.w800,
                                                fontSize: 15,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      _Waveform(
                                        active: isListening,
                                        level: soundLevel,
                                      ),
                                      const SizedBox(height: 10),
                                      Text(
                                        statusBody,
                                        style: const TextStyle(
                                          color: ServiceMenuScreen.muted,
                                          fontWeight: FontWeight.w700,
                                          height: 1.35,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 12),
                                if (quickActions.isNotEmpty)
                                  LayoutBuilder(
                                    builder: (context, constraints) {
                                      final width =
                                          (constraints.maxWidth - 12) / 2;
                                      return Wrap(
                                        spacing: 12,
                                        runSpacing: 12,
                                        children: [
                                          for (var i = 0;
                                              i < quickActions.length;
                                              i++)
                                            SizedBox(
                                              width: width,
                                              child: _xsezaQuickActionCard(
                                                label: quickActions[i],
                                                icon: _xsezaQuickActionIcons[
                                                    i %
                                                        _xsezaQuickActionIcons
                                                            .length],
                                                onTap: _askSezaSending
                                                    ? null
                                                    : () => unawaited(
                                                          submit(
                                                            quickActions[i],
                                                          ),
                                                        ),
                                              ),
                                            ),
                                        ],
                                      );
                                    },
                                  ),
                              ],
                            ),
                          ),
                        ),
                        if (sayExample.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              '${sayPrefixText()}: "$sayExample"',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: ServiceMenuScreen.muted,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: controller,
                                minLines: 1,
                                maxLines: 4,
                                textInputAction: TextInputAction.send,
                                style: const TextStyle(
                                  color: ServiceMenuScreen.ink,
                                  fontWeight: FontWeight.w700,
                                ),
                                onSubmitted: (_) => unawaited(submit()),
                                decoration: InputDecoration(
                                  hintText: _merchantAiText(
                                    en: 'Type your question...',
                                    fr: 'Ecrivez votre question...',
                                    ht: 'Ekri kestyon ou...',
                                  ),
                                  suffixIcon: IconButton(
                                    onPressed: _askSezaSending
                                        ? null
                                        : () => unawaited(submit()),
                                    icon: const Icon(Icons.send_rounded),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Center(
                          child: _xsezaBigMicButton(
                            isListening: isListening,
                            onTap: _askSezaSending
                                ? null
                                : () {
                                    if (isListening) {
                                      unawaited(
                                        stopListening(shouldSubmit: true),
                                      );
                                      return;
                                    }
                                    if (controller.text.trim().isNotEmpty) {
                                      unawaited(submit());
                                      return;
                                    }
                                    FocusScope.of(modalContext).unfocus();
                                    unawaited(startListening());
                                  },
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    ).whenComplete(() {
      sheetActive = false;
      unawaited(speech.cancel());
    });

    controller.dispose();
    scrollController.dispose();
  }

  Widget _insightChip({
    required IconData icon,
    required String label,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w800,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }

  Widget _insightSection({
    required String title,
    required IconData icon,
    required List<String> items,
  }) {
    if (items.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 16, color: ServiceMenuScreen.moncashOrange),
            const SizedBox(width: 6),
            Text(
              title,
              style: const TextStyle(
                color: ServiceMenuScreen.ink,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ...items
            .take(3)
            .map(
              (item) => Padding(
                padding: const EdgeInsets.only(bottom: 7),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(top: 6),
                      child: Icon(
                        Icons.circle,
                        size: 6,
                        color: ServiceMenuScreen.moncashOrange,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        item,
                        style: const TextStyle(
                          color: ServiceMenuScreen.muted,
                          fontWeight: FontWeight.w700,
                          height: 1.35,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
      ],
    );
  }

  Widget _merchantInsightsCard() {
    final summary = _merchantSummary;
    final noHistory = _history.isEmpty;
    final sourceLabel = summary == null
        ? (_merchantAiService.isConfigured ? 'Waiting for data' : 'Local only')
        : summary.isAiGenerated
        ? 'AI'
        : 'Local';
    final sourceColor = summary?.isAiGenerated == true
        ? const Color(0xFF22C55E)
        : ServiceMenuScreen.moncashOrange;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: ServiceMenuScreen.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: ServiceMenuScreen.stroke),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: const Color(0xFF0F172A),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.auto_awesome_rounded,
                  color: ServiceMenuScreen.moncashOrange,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _merchantAiText(
                        en: 'SezaPay AI Insights',
                        fr: 'Insights IA SezaPay',
                        ht: 'Insight IA SezaPay',
                      ),
                      style: TextStyle(
                        color: ServiceMenuScreen.ink,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      _merchantAiText(
                        en: 'Merchant summary, restock hints, and actions from POS history.',
                        fr: 'Resume marchand, reapprovisionnement et actions a partir de l historique POS.',
                        ht: 'Rezime machann, sijesyon restock ak aksyon soti nan istwa POS la.',
                      ),
                      style: TextStyle(
                        color: ServiceMenuScreen.muted,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Refresh insights',
                onPressed: noHistory || _merchantSummaryLoading
                    ? null
                    : () => unawaited(_refreshMerchantSummary()),
                icon: _merchantSummaryLoading
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: ServiceMenuScreen.moncashOrange,
                        ),
                      )
                    : const Icon(
                        Icons.refresh_rounded,
                        color: ServiceMenuScreen.moncashOrange,
                      ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _merchantAiLanguageSelector(
            onSelected: (language) =>
                _setMerchantAiLanguage(language, refreshSummary: true),
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _insightChip(
                  icon: summary?.isAiGenerated == true
                      ? Icons.cloud_done_rounded
                      : Icons.memory_rounded,
                  label: sourceLabel,
                  color: sourceColor,
                ),
                const SizedBox(width: 8),
                if (summary?.topCategory != null) ...[
                  _insightChip(
                    icon: Icons.sell_rounded,
                    label: 'Top ${summary!.topCategory}',
                    color: const Color(0xFF38BDF8),
                  ),
                  const SizedBox(width: 8),
                ],
                if (summary?.model != null && summary!.model!.trim().isNotEmpty)
                  _insightChip(
                    icon: Icons.tune_rounded,
                    label: summary.model!.trim(),
                    color: const Color(0xFFA78BFA),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              onPressed: () => unawaited(_openAskSezaAi()),
              style: OutlinedButton.styleFrom(
                foregroundColor: ServiceMenuScreen.ink,
                side: const BorderSide(color: ServiceMenuScreen.stroke),
                backgroundColor: const Color(0xFF0F172A),
              ),
              icon: const Icon(
                Icons.chat_bubble_outline_rounded,
                color: ServiceMenuScreen.moncashOrange,
              ),
              label: const Text(
                'Ask XSeza AI',
                style: TextStyle(fontWeight: FontWeight.w900),
              ),
            ),
          ),
          if (_merchantSummaryLoading && summary != null) ...[
            const SizedBox(height: 12),
            const LinearProgressIndicator(
              minHeight: 3,
              color: ServiceMenuScreen.moncashOrange,
              backgroundColor: Color(0xFF1E293B),
            ),
          ],
          const SizedBox(height: 12),
          if (noHistory)
            const Text(
              'Complete a few sales to unlock AI merchant insights.',
              style: TextStyle(
                color: ServiceMenuScreen.muted,
                fontWeight: FontWeight.w700,
                height: 1.4,
              ),
            )
          else if (summary == null)
            const Text(
              'Preparing merchant summary...',
              style: TextStyle(
                color: ServiceMenuScreen.muted,
                fontWeight: FontWeight.w700,
              ),
            )
          else ...[
            Text(
              summary.headline,
              style: const TextStyle(
                color: ServiceMenuScreen.ink,
                fontWeight: FontWeight.w900,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              summary.narrative,
              style: const TextStyle(
                color: ServiceMenuScreen.muted,
                fontWeight: FontWeight.w700,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 12),
            _insightSection(
              title: 'Takeaways',
              icon: Icons.insights_rounded,
              items: summary.takeaways,
            ),
            if (summary.takeaways.isNotEmpty) const SizedBox(height: 10),
            _insightSection(
              title: 'Restock Suggestions',
              icon: Icons.inventory_2_rounded,
              items: summary.restockSuggestions,
            ),
            if (summary.restockSuggestions.isNotEmpty)
              const SizedBox(height: 10),
            _insightSection(
              title: 'Action Items',
              icon: Icons.playlist_add_check_circle_rounded,
              items: summary.actionItems,
            ),
            if (summary.riskNote != null && summary.riskNote!.trim().isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF59E0B).withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: const Color(0xFFF59E0B).withValues(alpha: 0.28),
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Padding(
                        padding: EdgeInsets.only(top: 1),
                        child: Icon(
                          Icons.warning_amber_rounded,
                          color: Color(0xFFF59E0B),
                          size: 18,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          summary.riskNote!,
                          style: const TextStyle(
                            color: Color(0xFFFDE68A),
                            fontWeight: FontWeight.w700,
                            height: 1.35,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 10),
            Text(
              'Updated ${_formatDateTime(summary.generatedAt)}',
              style: const TextStyle(
                color: ServiceMenuScreen.muted,
                fontWeight: FontWeight.w700,
                fontSize: 11,
              ),
            ),
          ],
          if (!_merchantAiService.isConfigured) ...[
            const SizedBox(height: 10),
            const Text(
              'Set OPENAI_API_KEY for debug builds or point SEZA_AI_PROXY_BASE to your backend for production.',
              style: TextStyle(
                color: ServiceMenuScreen.muted,
                fontWeight: FontWeight.w700,
                fontSize: 11,
                height: 1.35,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _reportsChartCard() {
    final data = _lastDailyRevenue(days: 7);
    final maxValue = data.fold<double>(
      0,
      (max, item) => item.total > max ? item.total : max,
    );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: ServiceMenuScreen.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: ServiceMenuScreen.stroke),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Revenue (Last 7 Days)',
            style: TextStyle(
              color: ServiceMenuScreen.ink,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 130,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: data
                  .map((entry) {
                    final ratio = maxValue <= 0
                        ? 0.08
                        : (entry.total / maxValue).clamp(0.08, 1.0);
                    return Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Text(
                              entry.total <= 0
                                  ? '-'
                                  : _formatMoney(entry.total),
                              maxLines: 1,
                              overflow: TextOverflow.fade,
                              softWrap: false,
                              style: const TextStyle(
                                color: ServiceMenuScreen.muted,
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Container(
                              height: 88 * ratio,
                              decoration: BoxDecoration(
                                color: ServiceMenuScreen.moncashOrange,
                                borderRadius: BorderRadius.circular(6),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              _dayShort(entry.day),
                              style: const TextStyle(
                                color: ServiceMenuScreen.muted,
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  })
                  .toList(growable: false),
            ),
          ),
        ],
      ),
    );
  }

  Widget _reportsTopProductsCard() {
    final top = _topProducts();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: ServiceMenuScreen.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: ServiceMenuScreen.stroke),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Top Products',
            style: TextStyle(
              color: ServiceMenuScreen.ink,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 8),
          if (top.isEmpty)
            const Text(
              'No sales yet.',
              style: TextStyle(
                color: ServiceMenuScreen.muted,
                fontWeight: FontWeight.w700,
              ),
            )
          else
            ...top.map(
              (item) => Padding(
                padding: const EdgeInsets.only(bottom: 7),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        item.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: ServiceMenuScreen.ink,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${item.quantity}x',
                      style: const TextStyle(
                        color: ServiceMenuScreen.muted,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      _formatMoney(item.revenue),
                      style: const TextStyle(
                        color: ServiceMenuScreen.moncashOrange,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildReportsTab() {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
        child: ListView(
          children: [
            _serviceAssistantSection(
              context,
              serviceKey: 'boutik',
              resellerId: widget.resellerId,
              accentColor: ServiceMenuScreen.moncashOrange,
            ),
            const SizedBox(height: 12),
            _merchantInsightsCard(),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _kpiCard(
                    label: 'Total Earnings',
                    value: _formatMoney(_historyTotalRevenue),
                    icon: Icons.paid_rounded,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _kpiCard(
                    label: 'Total Orders',
                    value: _history.length.toString(),
                    icon: Icons.receipt_long_rounded,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _kpiCard(
                    label: 'Avg Ticket',
                    value: _formatMoney(_historyAverageTicket),
                    icon: Icons.analytics_rounded,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _kpiCard(
                    label: 'Items Sold',
                    value: _historyTotalItems.toString(),
                    icon: Icons.inventory_2_rounded,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _reportsChartCard(),
            const SizedBox(height: 12),
            _reportsTopProductsCard(),
          ],
        ),
      ),
    );
  }

  List<Widget> _tabs() {
    return [
      _buildSalesTab(),
      _buildOrdersTab(),
      _buildManageTab(),
      _buildReportsTab(),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final ownerLabel = widget.agentName.isEmpty
        ? widget.resellerId
        : widget.agentName;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _handleBackIntent();
      },
      child: Scaffold(
        backgroundColor: ServiceMenuScreen.bg,
        appBar: AppBar(
          backgroundColor: ServiceMenuScreen.bg,
          leading: IconButton(
            tooltip: 'Quitter',
            onPressed: _handleBackIntent,
            icon: const Icon(Icons.arrow_back_rounded),
          ),
          titleSpacing: 14,
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                ownerLabel,
                style: const TextStyle(
                  color: ServiceMenuScreen.moncashOrange,
                  fontWeight: FontWeight.w900,
                  fontSize: 19,
                ),
                overflow: TextOverflow.ellipsis,
              ),
              Text(
                _businessSubtitle == null
                    ? _businessTitle
                    : '$_businessTitle • ${_businessSubtitle!}',
                style: const TextStyle(
                  color: ServiceMenuScreen.muted,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
          actions: [
            IconButton(
              tooltip: 'Business Profile',
              onPressed: () => unawaited(_openBusinessProfile()),
              icon: const Icon(Icons.store_rounded),
            ),
            if (_selectedTabIndex == 1)
              IconButton(
                tooltip: 'Clear Order',
                onPressed: _clearCart,
                icon: const Icon(Icons.delete_sweep_rounded),
              ),
            IconButton(
              tooltip: 'Scan',
              onPressed: _scanAndAddToOrder,
              icon: const Icon(Icons.qr_code_scanner_rounded),
            ),
          ],
        ),
        body: IndexedStack(index: _selectedTabIndex, children: _tabs()),
        bottomNavigationBar: SafeArea(
          top: false,
          child: NavigationBar(
            selectedIndex: _selectedTabIndex,
            onDestinationSelected: (index) {
              _switchTab(index);
            },
            backgroundColor: ServiceMenuScreen.card,
            indicatorColor: ServiceMenuScreen.moncashOrange.withValues(
              alpha: 0.20,
            ),
            labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.point_of_sale_rounded),
                label: 'Sales',
              ),
              NavigationDestination(
                icon: Icon(Icons.shopping_bag_rounded),
                label: 'Orders',
              ),
              NavigationDestination(
                icon: Icon(Icons.category_rounded),
                label: 'Manage',
              ),
              NavigationDestination(
                icon: Icon(Icons.bar_chart_rounded),
                label: 'Reports',
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BoutikAddProductPage extends StatefulWidget {
  final String initialBarcode;
  final List<_BoutikProduct> existingCatalog;
  final Future<_BoutikExternalProduct?> Function(String barcode)
  lookupExternalProduct;
  final _BoutikProduct? initialProduct;
  final bool autoLookupInitialBarcode;

  const _BoutikAddProductPage({
    required this.initialBarcode,
    required this.existingCatalog,
    required this.lookupExternalProduct,
    this.initialProduct,
    this.autoLookupInitialBarcode = false,
  });

  @override
  State<_BoutikAddProductPage> createState() => _BoutikAddProductPageState();
}

class _BoutikBusinessProfile {
  final String businessName;
  final String businessCategory;
  final double? posFeePercent;
  final bool requireProfile;
  final bool useCategoryPosFees;
  final Map<String, double> categoryPosFeePercents;

  const _BoutikBusinessProfile({
    required this.businessName,
    required this.businessCategory,
    this.posFeePercent,
    this.requireProfile = true,
    this.useCategoryPosFees = false,
    this.categoryPosFeePercents = const <String, double>{},
  });

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'businessName': businessName,
      'businessCategory': businessCategory,
      'posFeePercent': posFeePercent,
      'requireProfile': requireProfile,
      'useCategoryPosFees': useCategoryPosFees,
      'categoryPosFeePercents': categoryPosFeePercents,
    };
  }

  static _BoutikBusinessProfile? fromJson(Map<String, dynamic> raw) {
    final businessName = (raw['businessName'] ?? '').toString().trim();
    final businessCategory = (raw['businessCategory'] ?? '').toString().trim();
    final posFeeRaw = raw['posFeePercent'] ?? raw['pos_fee_percent'];
    double? posFeePercent;
    if (posFeeRaw is num) {
      posFeePercent = posFeeRaw.toDouble();
    } else if (posFeeRaw is String) {
      posFeePercent = double.tryParse(posFeeRaw.trim().replaceAll(',', '.'));
    }
    final requireProfileRaw = raw['requireProfile'] ?? raw['require_profile'];
    final useCategoryRaw =
        raw['useCategoryPosFees'] ?? raw['use_category_fees'];
    final requireProfile = requireProfileRaw == null
        ? true
        : (requireProfileRaw is num
              ? requireProfileRaw != 0
              : requireProfileRaw.toString().toLowerCase() == 'true' ||
                    requireProfileRaw.toString() == '1');
    final useCategoryPosFees = useCategoryRaw == null
        ? false
        : (useCategoryRaw is num
              ? useCategoryRaw != 0
              : useCategoryRaw.toString().toLowerCase() == 'true' ||
                    useCategoryRaw.toString() == '1');

    final mapRaw = raw['categoryPosFeePercents'] ?? raw['category_pos_fees'];
    final categoryPosFeePercents = <String, double>{};
    if (mapRaw is Map) {
      for (final entry in mapRaw.entries) {
        final key = entry.key.toString().trim().toLowerCase();
        if (key.isEmpty) continue;
        final value = entry.value;
        double? fee;
        if (value is num) {
          fee = value.toDouble();
        } else if (value is String) {
          fee = double.tryParse(value.trim().replaceAll(',', '.'));
        }
        if (fee == null) continue;
        categoryPosFeePercents[key] = fee.clamp(0, 100).toDouble();
      }
    }
    if (businessName.isEmpty || businessCategory.isEmpty) return null;
    return _BoutikBusinessProfile(
      businessName: businessName,
      businessCategory: businessCategory,
      posFeePercent: posFeePercent,
      requireProfile: requireProfile,
      useCategoryPosFees: useCategoryPosFees,
      categoryPosFeePercents: categoryPosFeePercents,
    );
  }
}

class _BoutikBusinessProfilePage extends StatefulWidget {
  final String ownerName;
  final String initialName;
  final String initialCategory;
  final bool required;

  const _BoutikBusinessProfilePage({
    required this.ownerName,
    required this.initialName,
    required this.initialCategory,
    this.required = false,
  });

  @override
  State<_BoutikBusinessProfilePage> createState() =>
      _BoutikBusinessProfilePageState();
}

class _BoutikBusinessProfilePageState
    extends State<_BoutikBusinessProfilePage> {
  static const List<String> _categoryOptions = <String>[
    'Mini Market / Episri',
    'Supermarket',
    'Restaurant / Manje',
    'Street Food / Fritay',
    'Bakery / Boulangerie',
    'Pharmacy / Famasi',
    'Phone & Accessories',
    'Electronics / Electromenager',
    'Cyber Cafe & Print',
    'Cosmetics & Beauty',
    'Fashion / Shoes',
    'Hardware / Quincaillerie',
    'Auto Parts / Pyes machin',
    'Money Transfer / Services',
    'Grocery',
    'Restaurant',
    'Pharmacy',
    'Electronics',
    'Beauty',
  ];

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _businessNameController;
  String? _selectedCategory;

  @override
  void initState() {
    super.initState();
    _businessNameController = TextEditingController(text: widget.initialName);
    final initial = widget.initialCategory.trim();
    _selectedCategory = _categoryOptions.contains(initial) ? initial : null;
  }

  @override
  void dispose() {
    _businessNameController.dispose();
    super.dispose();
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final businessName = _businessNameController.text.trim();
    final businessCategory = (_selectedCategory ?? '').trim();
    if (businessCategory.isEmpty) return;

    Navigator.pop(
      context,
      _BoutikBusinessProfile(
        businessName: businessName,
        businessCategory: businessCategory,
        posFeePercent: null,
      ),
    );
  }

  Widget _adminSetupCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF7ED),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFFED7AA)),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.verified_user_rounded,
                color: Color(0xFF9A3412),
                size: 18,
              ),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Admin Setup Required',
                  style: TextStyle(
                    color: Color(0xFF9A3412),
                    fontWeight: FontWeight.w900,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 8),
          Text(
            'Complete these fields to unlock full POS operations:',
            style: TextStyle(
              color: Color(0xFF9A3412),
              fontWeight: FontWeight.w700,
              fontSize: 12,
            ),
          ),
          SizedBox(height: 6),
          Text(
            '• Owner\n• Business Name\n• Business Category',
            style: TextStyle(
              color: Color(0xFF7C2D12),
              fontWeight: FontWeight.w800,
              fontSize: 12,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !widget.required,
      child: Scaffold(
        backgroundColor: ServiceMenuScreen.bg,
        appBar: AppBar(
          backgroundColor: ServiceMenuScreen.bg,
          automaticallyImplyLeading: !widget.required,
          title: const Text(
            'Business Profile',
            style: TextStyle(
              color: ServiceMenuScreen.moncashOrange,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (widget.required) _adminSetupCard(),
                  if (widget.required) const SizedBox(height: 12),
                  TextFormField(
                    initialValue: widget.ownerName,
                    enabled: false,
                    style: const TextStyle(color: ServiceMenuScreen.muted),
                    decoration: const InputDecoration(labelText: 'Owner'),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _businessNameController,
                    textCapitalization: TextCapitalization.words,
                    style: const TextStyle(color: ServiceMenuScreen.ink),
                    decoration: const InputDecoration(
                      labelText: 'Business Name',
                      hintText: 'Ex: Stanley Market',
                    ),
                    validator: (value) {
                      if ((value ?? '').trim().isEmpty) {
                        return 'Business name is required.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: _selectedCategory,
                    decoration: const InputDecoration(
                      labelText: 'Business Category',
                    ),
                    dropdownColor: ServiceMenuScreen.card,
                    items: _categoryOptions
                        .map(
                          (category) => DropdownMenuItem<String>(
                            value: category,
                            child: Text(
                              category,
                              style: const TextStyle(
                                color: ServiceMenuScreen.ink,
                              ),
                            ),
                          ),
                        )
                        .toList(growable: false),
                    onChanged: (value) =>
                        setState(() => _selectedCategory = value),
                    validator: (value) {
                      if ((value ?? '').trim().isEmpty) {
                        return 'Business category is required.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Saving category preloads starter products for Haitian businesses.',
                    style: TextStyle(
                      color: ServiceMenuScreen.muted,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                  const Spacer(),
                  if (!widget.required)
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Cancel'),
                      ),
                    ),
                  if (!widget.required) const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: _save,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: ServiceMenuScreen.moncashOrange,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      icon: const Icon(Icons.save_rounded),
                      label: const Text(
                        'Save Profile',
                        style: TextStyle(fontWeight: FontWeight.w900),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BoutikAddProductPageState extends State<_BoutikAddProductPage> {
  late final TextEditingController _barcodeController;
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _categoryController = TextEditingController();
  final TextEditingController _priceController = TextEditingController();
  final TextEditingController _stockController = TextEditingController();
  final TextEditingController _imageController = TextEditingController();
  final ImagePicker _imagePicker = ImagePicker();

  var _loadingLookup = false;
  var _photoRequired = false;
  String? _pickedImageDataUri;

  bool get _isEditing => widget.initialProduct != null;

  String _normalizeBarcode(String raw) =>
      raw.replaceAll(RegExp(r'\s+'), '').trim();

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.maybeOf(
      context,
    )?.showSnackBar(SnackBar(content: Text(message)));
  }

  bool _isDataImage(String value) {
    return value.toLowerCase().startsWith('data:image');
  }

  String? get _effectiveImageRef {
    final manualUrl = _imageController.text.trim();
    if (manualUrl.isNotEmpty) return manualUrl;
    final picked = (_pickedImageDataUri ?? '').trim();
    return picked.isEmpty ? null : picked;
  }

  void _setImageRef(String? value) {
    final ref = (value ?? '').trim();
    if (ref.isEmpty) {
      _pickedImageDataUri = null;
      _imageController.clear();
      return;
    }
    if (_isDataImage(ref)) {
      _pickedImageDataUri = ref;
      _imageController.clear();
      return;
    }
    _pickedImageDataUri = null;
    _imageController.text = ref;
  }

  @override
  void initState() {
    super.initState();
    _barcodeController = TextEditingController(text: widget.initialBarcode);

    final initial = widget.initialProduct;
    if (initial != null) {
      _nameController.text = initial.name;
      _categoryController.text = initial.category;
      _priceController.text = initial.unitPrice.toStringAsFixed(2);
      _stockController.text = initial.stockQty.toString();
      _setImageRef(initial.imageUrl);
    }

    if (widget.autoLookupInitialBarcode && initial == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final barcode = _normalizeBarcode(_barcodeController.text);
        if (barcode.isEmpty) return;
        unawaited(_prefillForBarcode(barcode));
      });
    }
  }

  Future<void> _scanBarcodeIntoField() async {
    final scanned = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => const _BoutikBarcodeScannerPage()),
    );
    if (!mounted || scanned == null) return;
    final barcode = _normalizeBarcode(scanned);
    if (barcode.isEmpty) return;
    _barcodeController.text = barcode;
    await _prefillForBarcode(barcode);
  }

  Future<void> _prefillForBarcode(String barcode) async {
    _BoutikProduct? existing;
    for (final item in widget.existingCatalog) {
      if (item.barcode == barcode) {
        existing = item;
        break;
      }
    }

    if (existing != null) {
      _nameController.text = existing.name;
      _categoryController.text = existing.category;
      _priceController.text = existing.unitPrice.toStringAsFixed(2);
      _setImageRef(existing.imageUrl);
      setState(() => _photoRequired = false);
      return;
    }

    setState(() => _loadingLookup = true);
    final lookedUp = await widget.lookupExternalProduct(barcode);
    if (!mounted) return;
    final hasLookup =
        (lookedUp?.name ?? '').trim().isNotEmpty ||
        (lookedUp?.imageUrl ?? '').trim().isNotEmpty;

    setState(() {
      _loadingLookup = false;
      _photoRequired = !hasLookup;
    });

    if ((lookedUp?.name ?? '').isNotEmpty &&
        _nameController.text.trim().isEmpty) {
      _nameController.text = lookedUp!.name!;
    }

    if ((lookedUp?.category ?? '').isNotEmpty &&
        _categoryController.text.trim().isEmpty) {
      _categoryController.text = lookedUp!.category!;
    }

    if ((lookedUp?.imageUrl ?? '').isNotEmpty &&
        (_effectiveImageRef ?? '').isEmpty) {
      _setImageRef(lookedUp!.imageUrl);
    }

    if (!hasLookup) {
      _showSnack('Produit non trouvé. Ajoutez une photo avant de sauvegarder.');
    }
  }

  Future<void> _pickPhoto(ImageSource source) async {
    final picked = await _imagePicker.pickImage(
      source: source,
      maxWidth: 1200,
      imageQuality: 85,
    );
    if (picked == null || !mounted) return;
    final bytes = await picked.readAsBytes();
    if (!mounted || bytes.isEmpty) return;

    setState(() {
      _pickedImageDataUri = 'data:image/jpeg;base64,${base64Encode(bytes)}';
      _photoRequired = false;
    });
  }

  Future<void> _openPhotoPicker() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: ServiceMenuScreen.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (sheetContext) {
        Widget option({
          required IconData icon,
          required String label,
          required Future<void> Function() onTap,
        }) {
          return ListTile(
            leading: Icon(icon, color: ServiceMenuScreen.moncashOrange),
            title: Text(
              label,
              style: const TextStyle(
                color: ServiceMenuScreen.ink,
                fontWeight: FontWeight.w800,
              ),
            ),
            onTap: () async {
              Navigator.pop(sheetContext);
              await onTap();
            },
          );
        }

        return SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              option(
                icon: Icons.photo_camera_rounded,
                label: 'Prendre photo',
                onTap: () => _pickPhoto(ImageSource.camera),
              ),
              option(
                icon: Icons.photo_library_rounded,
                label: 'Choisir galerie',
                onTap: () => _pickPhoto(ImageSource.gallery),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _imagePreview(String ref) {
    Widget preview;
    if (ref.startsWith('http://') || ref.startsWith('https://')) {
      preview = Image.network(
        ref,
        width: 120,
        height: 120,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) =>
            const Icon(Icons.broken_image_rounded),
      );
    } else if (_isDataImage(ref)) {
      try {
        final comma = ref.indexOf(',');
        final bytes = comma > 0
            ? base64Decode(ref.substring(comma + 1))
            : Uint8List(0);
        preview = bytes.isEmpty
            ? const Icon(Icons.broken_image_rounded)
            : Image.memory(bytes, width: 120, height: 120, fit: BoxFit.cover);
      } catch (_) {
        preview = const Icon(Icons.broken_image_rounded);
      }
    } else {
      preview = const Icon(Icons.image_not_supported_rounded);
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: 120,
        height: 120,
        color: const Color(0xFF0F172A),
        child: preview,
      ),
    );
  }

  void _submit() {
    final barcode = _normalizeBarcode(_barcodeController.text);
    final name = _nameController.text.trim();
    final category = _categoryController.text.trim();
    final unitPrice = double.tryParse(
      _priceController.text.trim().replaceAll(',', '.'),
    );
    final stockQty = int.tryParse(_stockController.text.trim()) ?? 0;

    if (barcode.isEmpty ||
        name.isEmpty ||
        category.isEmpty ||
        unitPrice == null ||
        unitPrice <= 0) {
      _showSnack('Entrez barcode, nom, catégorie et prix valides.');
      return;
    }

    final imageRef = _effectiveImageRef ?? '';
    if (_photoRequired && imageRef.isEmpty) {
      _showSnack('Ajoutez une photo avant de sauvegarder ce produit.');
      return;
    }

    Navigator.pop(
      context,
      _BoutikProduct(
        barcode: barcode,
        name: name,
        category: category,
        unitPrice: unitPrice,
        stockQty: stockQty < 0 ? 0 : stockQty,
        imageUrl: imageRef.isEmpty ? null : imageRef,
      ),
    );
  }

  @override
  void dispose() {
    _barcodeController.dispose();
    _nameController.dispose();
    _categoryController.dispose();
    _priceController.dispose();
    _stockController.dispose();
    _imageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ServiceMenuScreen.bg,
      appBar: AppBar(
        backgroundColor: ServiceMenuScreen.bg,
        title: Text(
          _isEditing ? 'Edit Product' : 'Add Product',
          style: const TextStyle(
            color: ServiceMenuScreen.moncashOrange,
            fontWeight: FontWeight.w900,
          ),
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
          child: Column(
            children: [
              Expanded(
                child: ListView(
                  children: [
                    TextField(
                      controller: _barcodeController,
                      keyboardType: TextInputType.text,
                      style: const TextStyle(color: ServiceMenuScreen.ink),
                      decoration: InputDecoration(
                        labelText: 'Code produit / barcode',
                        hintText: 'Ex: 6111255542918',
                        suffixIcon: IconButton(
                          tooltip: 'Scanner QR/Barcode',
                          onPressed: _scanBarcodeIntoField,
                          icon: const Icon(Icons.qr_code_scanner_rounded),
                        ),
                      ),
                      onSubmitted: (value) =>
                          _prefillForBarcode(_normalizeBarcode(value)),
                    ),
                    const SizedBox(height: 10),
                    if (_loadingLookup)
                      const LinearProgressIndicator(minHeight: 2),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _nameController,
                      textCapitalization: TextCapitalization.words,
                      style: const TextStyle(color: ServiceMenuScreen.ink),
                      decoration: const InputDecoration(
                        labelText: 'Nom produit',
                        hintText: 'Ex: Riz Premium 2lb',
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _categoryController,
                      textCapitalization: TextCapitalization.words,
                      style: const TextStyle(color: ServiceMenuScreen.ink),
                      decoration: const InputDecoration(
                        labelText: 'Catégorie',
                        hintText: 'Ex: Food, Drink, Care...',
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _priceController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      style: const TextStyle(color: ServiceMenuScreen.ink),
                      decoration: const InputDecoration(
                        labelText: 'Prix vente (USD)',
                        hintText: 'Ex: 3.50',
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _stockController,
                      keyboardType: TextInputType.number,
                      style: const TextStyle(color: ServiceMenuScreen.ink),
                      decoration: const InputDecoration(
                        labelText: 'Stock qty',
                        hintText: 'Ex: 20',
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _imageController,
                      style: const TextStyle(color: ServiceMenuScreen.ink),
                      decoration: const InputDecoration(
                        labelText: 'Image URL (optionnel)',
                        hintText: 'https://.../product.jpg',
                      ),
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: _openPhotoPicker,
                      icon: const Icon(Icons.add_a_photo_rounded),
                      label: Text(
                        _photoRequired
                            ? 'Ajouter photo (obligatoire)'
                            : 'Ajouter photo',
                      ),
                    ),
                    if ((_effectiveImageRef ?? '').isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Row(children: [_imagePreview(_effectiveImageRef!)]),
                    ],
                  ],
                ),
              ),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _submit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: ServiceMenuScreen.moncashOrange,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  icon: const Icon(Icons.save_rounded),
                  label: Text(
                    _isEditing ? 'Update Product' : 'Save Product',
                    style: const TextStyle(fontWeight: FontWeight.w900),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BoutikBarcodeScannerPage extends StatefulWidget {
  const _BoutikBarcodeScannerPage();

  @override
  State<_BoutikBarcodeScannerPage> createState() =>
      _BoutikBarcodeScannerPageState();
}

class _BoutikBarcodeScannerPageState extends State<_BoutikBarcodeScannerPage> {
  late final MobileScannerController _scannerController;
  late final AudioPlayer _scanClickPlayer;
  var _didReturnCode = false;
  var _torchEnabled = false;

  @override
  void initState() {
    super.initState();
    _scannerController = MobileScannerController(
      detectionSpeed: DetectionSpeed.noDuplicates,
      facing: CameraFacing.back,
    );
    _scanClickPlayer = AudioPlayer();
    unawaited(_scanClickPlayer.setReleaseMode(ReleaseMode.stop));
    unawaited(_scanClickPlayer.setPlayerMode(PlayerMode.lowLatency));
    unawaited(_scanClickPlayer.setVolume(1.0));
  }

  Future<void> _playScanFeedback() async {
    try {
      await _scanClickPlayer.play(
        AssetSource('sounds/scan_click.wav'),
        mode: PlayerMode.lowLatency,
        volume: 1.0,
      );
    } catch (_) {
      await SystemSound.play(SystemSoundType.alert);
    }
    await HapticFeedback.heavyImpact();
  }

  void _onDetect(BarcodeCapture capture) {
    if (_didReturnCode) return;
    for (final barcode in capture.barcodes) {
      final raw = (barcode.rawValue ?? '').trim();
      if (raw.isEmpty) continue;
      _didReturnCode = true;
      unawaited(_playScanFeedback());
      unawaited(_scannerController.stop());
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        Navigator.of(context).pop(raw);
      });
      return;
    }
  }

  Future<void> _toggleTorch() async {
    await _scannerController.toggleTorch();
    if (!mounted) return;
    setState(() => _torchEnabled = !_torchEnabled);
  }

  @override
  void dispose() {
    _scannerController.dispose();
    unawaited(_scanClickPlayer.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        title: const Text('Scanner code-barres'),
        actions: [
          IconButton(
            tooltip: 'Lampe',
            onPressed: _toggleTorch,
            icon: Icon(
              _torchEnabled
                  ? Icons.flashlight_off_rounded
                  : Icons.flashlight_on_rounded,
            ),
          ),
          IconButton(
            tooltip: 'Changer caméra',
            onPressed: _scannerController.switchCamera,
            icon: const Icon(Icons.cameraswitch_rounded),
          ),
        ],
      ),
      body: Stack(
        children: [
          MobileScanner(controller: _scannerController, onDetect: _onDetect),
          Center(
            child: IgnorePointer(
              child: Container(
                width: 260,
                height: 180,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: ServiceMenuScreen.moncashOrange,
                    width: 3,
                  ),
                ),
              ),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              margin: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xCC000000),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Text(
                'Alignez le code-barres dans le cadre pour ajouter le produit au panier.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BoutikProduct {
  final String barcode;
  final String name;
  final String category;
  final double unitPrice;
  final int stockQty;
  final String? imageUrl;

  const _BoutikProduct({
    required this.barcode,
    required this.name,
    required this.category,
    required this.unitPrice,
    this.stockQty = 0,
    this.imageUrl,
  });

  _BoutikProduct copyWith({
    String? barcode,
    String? name,
    String? category,
    double? unitPrice,
    int? stockQty,
    String? imageUrl,
  }) {
    return _BoutikProduct(
      barcode: barcode ?? this.barcode,
      name: name ?? this.name,
      category: category ?? this.category,
      unitPrice: unitPrice ?? this.unitPrice,
      stockQty: stockQty ?? this.stockQty,
      imageUrl: imageUrl ?? this.imageUrl,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'barcode': barcode,
      'name': name,
      'category': category,
      'unitPrice': unitPrice,
      'stockQty': stockQty,
      'imageUrl': imageUrl,
    };
  }

  static _BoutikProduct? fromJson(Map<String, dynamic> raw) {
    final barcode = (raw['barcode'] ?? raw['code'] ?? raw['sku'] ?? '')
        .toString()
        .trim();
    final name = (raw['name'] ?? raw['product_name'] ?? '').toString().trim();
    final category = (raw['category'] ?? raw['categoryName'] ?? 'General')
        .toString()
        .trim();

    final priceRaw =
        raw['unitPrice'] ??
        raw['unit_price'] ??
        raw['price'] ??
        raw['price_usd'];
    double? unitPrice;
    if (priceRaw is num) {
      unitPrice = priceRaw.toDouble();
    } else if (priceRaw is String) {
      unitPrice = double.tryParse(priceRaw.trim().replaceAll(',', '.'));
    }

    if (barcode.isEmpty ||
        name.isEmpty ||
        category.isEmpty ||
        unitPrice == null ||
        unitPrice <= 0) {
      return null;
    }
    final image = (raw['imageUrl'] ?? raw['image_url'] ?? '').toString().trim();
    final stockRaw = raw['stockQty'] ?? raw['stock_qty'] ?? raw['stock'] ?? 0;
    int stockQty = 0;
    if (stockRaw is num) {
      stockQty = stockRaw.toInt();
    } else if (stockRaw is String) {
      stockQty = int.tryParse(stockRaw.trim()) ?? 0;
    }
    return _BoutikProduct(
      barcode: barcode,
      name: name,
      category: category,
      unitPrice: unitPrice,
      stockQty: stockQty < 0 ? 0 : stockQty,
      imageUrl: image.isEmpty ? null : image,
    );
  }
}

class _BoutikCartLine {
  _BoutikProduct product;
  int quantity;

  _BoutikCartLine({required this.product, required this.quantity});

  double get totalPrice => product.unitPrice * quantity;
}

class _BoutikExternalProduct {
  final String? name;
  final String? imageUrl;
  final String? category;

  const _BoutikExternalProduct({this.name, this.imageUrl, this.category});
}

class _BoutikSaleLine {
  final String barcode;
  final String name;
  final String category;
  final int quantity;
  final double unitPrice;

  const _BoutikSaleLine({
    required this.barcode,
    required this.name,
    required this.category,
    required this.quantity,
    required this.unitPrice,
  });

  double get total => unitPrice * quantity;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'barcode': barcode,
      'name': name,
      'category': category,
      'quantity': quantity,
      'unitPrice': unitPrice,
    };
  }

  static _BoutikSaleLine? fromJson(Map<String, dynamic> raw) {
    final barcode = (raw['barcode'] ?? '').toString().trim();
    final name = (raw['name'] ?? '').toString().trim();
    final category = (raw['category'] ?? 'General').toString().trim();

    final qtyRaw = raw['quantity'];
    int? quantity;
    if (qtyRaw is int) {
      quantity = qtyRaw;
    } else if (qtyRaw is num) {
      quantity = qtyRaw.toInt();
    } else if (qtyRaw is String) {
      quantity = int.tryParse(qtyRaw.trim());
    }

    final priceRaw = raw['unitPrice'];
    double? unitPrice;
    if (priceRaw is num) {
      unitPrice = priceRaw.toDouble();
    } else if (priceRaw is String) {
      unitPrice = double.tryParse(priceRaw.trim().replaceAll(',', '.'));
    }

    if (barcode.isEmpty ||
        name.isEmpty ||
        category.isEmpty ||
        quantity == null ||
        quantity <= 0 ||
        unitPrice == null ||
        unitPrice <= 0) {
      return null;
    }

    return _BoutikSaleLine(
      barcode: barcode,
      name: name,
      category: category,
      quantity: quantity,
      unitPrice: unitPrice,
    );
  }
}

class _BoutikProcessedPayment {
  final _BoutikPaymentMethod method;
  final double amount;
  final String reference;
  final double? cashReceived;
  final double changeAmount;

  const _BoutikProcessedPayment({
    required this.method,
    required this.amount,
    required this.reference,
    this.cashReceived,
    this.changeAmount = 0,
  });
}

class _BoutikApiException implements Exception {
  final String message;
  const _BoutikApiException(this.message);
}

class _BoutikSaleRecord {
  final String id;
  final DateTime createdAt;
  final String cashier;
  final _BoutikPaymentMethod paymentMethod;
  final List<_BoutikSaleLine> lines;
  final double taxAmount;
  final double posFeeAmount;
  final double posFeePercent;
  final bool usedCategoryFees;

  const _BoutikSaleRecord({
    required this.id,
    required this.createdAt,
    required this.cashier,
    required this.paymentMethod,
    required this.lines,
    this.taxAmount = 0,
    this.posFeeAmount = 0,
    this.posFeePercent = 0,
    this.usedCategoryFees = false,
  });

  double get subtotal => lines.fold<double>(0, (sum, line) => sum + line.total);

  double get total => subtotal + taxAmount + posFeeAmount;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'createdAt': createdAt.toIso8601String(),
      'cashier': cashier,
      'paymentMethod': paymentMethod.name,
      'lines': lines.map((line) => line.toJson()).toList(),
      'taxAmount': taxAmount,
      'posFeeAmount': posFeeAmount,
      'posFeePercent': posFeePercent,
      'usedCategoryFees': usedCategoryFees,
    };
  }

  static _BoutikSaleRecord? fromJson(Map<String, dynamic> raw) {
    final id = (raw['id'] ?? '').toString().trim();
    final cashier = (raw['cashier'] ?? '').toString().trim();

    final createdRaw = (raw['createdAt'] ?? '').toString().trim();
    final createdAt = DateTime.tryParse(createdRaw);

    final methodRaw = (raw['paymentMethod'] ?? '').toString().trim();
    _BoutikPaymentMethod? method;
    for (final candidate in _BoutikPaymentMethod.values) {
      if (candidate.name == methodRaw) {
        method = candidate;
        break;
      }
    }

    final linesRaw = raw['lines'];
    final parsedLines = <_BoutikSaleLine>[];
    if (linesRaw is List) {
      for (final entry in linesRaw) {
        if (entry is! Map) continue;
        final mapped = entry.map(
          (key, value) => MapEntry(key.toString(), value),
        );
        final line = _BoutikSaleLine.fromJson(mapped);
        if (line != null) parsedLines.add(line);
      }
    }

    if (id.isEmpty ||
        cashier.isEmpty ||
        createdAt == null ||
        method == null ||
        parsedLines.isEmpty) {
      return null;
    }

    final taxAmountRaw = raw['taxAmount'] ?? raw['tax_amount'];
    final posFeeAmountRaw = raw['posFeeAmount'] ?? raw['pos_fee_amount'];
    final posFeePercentRaw = raw['posFeePercent'] ?? raw['pos_fee_percent'];
    final usedCategoryFeesRaw =
        raw['usedCategoryFees'] ?? raw['used_category_fees'];

    double toDouble(dynamic value) {
      if (value is num) return value.toDouble();
      return double.tryParse((value ?? '').toString()) ?? 0;
    }

    return _BoutikSaleRecord(
      id: id,
      createdAt: createdAt,
      cashier: cashier,
      paymentMethod: method,
      lines: parsedLines,
      taxAmount: toDouble(taxAmountRaw),
      posFeeAmount: toDouble(posFeeAmountRaw),
      posFeePercent: toDouble(posFeePercentRaw),
      usedCategoryFees:
          usedCategoryFeesRaw == true ||
          usedCategoryFeesRaw == 1 ||
          usedCategoryFeesRaw == '1' ||
          usedCategoryFeesRaw == 'true',
    );
  }
}

class _BoutikTopProduct {
  final String name;
  final int quantity;
  final double revenue;

  const _BoutikTopProduct({
    required this.name,
    required this.quantity,
    required this.revenue,
  });
}

class _BoutikDailyRevenue {
  final DateTime day;
  final double total;

  const _BoutikDailyRevenue({required this.day, required this.total});
}

enum _BoutikPaymentMethod { cash, card, mobile }

enum _BoutikOrdersView { orders, history }

enum _BoutikManageView { products, categories }

extension _BoutikPaymentMethodUi on _BoutikPaymentMethod {
  String get label {
    return switch (this) {
      _BoutikPaymentMethod.cash => 'Cash',
      _BoutikPaymentMethod.card => 'Card',
      _BoutikPaymentMethod.mobile => 'Mobile Money',
    };
  }

  IconData get icon {
    return switch (this) {
      _BoutikPaymentMethod.cash => Icons.payments_rounded,
      _BoutikPaymentMethod.card => Icons.credit_card_rounded,
      _BoutikPaymentMethod.mobile => Icons.phone_android_rounded,
    };
  }
}
