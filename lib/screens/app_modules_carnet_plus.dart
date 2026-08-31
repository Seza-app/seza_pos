part of 'app_modules.dart';

const Color _carnetBg = Color(0xFFFFF7F0);
const Color _carnetCard = Colors.white;
const Color _carnetCardAlt = Color(0xFFFFF1E3);
const Color _carnetStroke = Color(0xFFE8D2BC);
const Color _carnetStrokeStrong = Color(0xFFD9B18A);
const Color _carnetInk = Color(0xFF162338);
const Color _carnetMuted = Color(0xFF6F5B45);
const Color _carnetAccent = Color(0xFFE67E22);
const Color _carnetInfo = Color(0xFFC96A16);
const Color _carnetGold = Color(0xFFB7791F);
const Color _carnetDanger = Color(0xFFB42318);
const Color _carnetDeposit = Color(0xFFF28C28);
const Color _carnetWithdrawal = Color(0xFFB54708);
const String _carnetCurrency = 'USD';

ThemeData _carnetTheme(BuildContext context) {
  final base = Theme.of(context);
  final scheme =
      ColorScheme.fromSeed(
        seedColor: _carnetAccent,
        brightness: Brightness.light,
      ).copyWith(
        primary: _carnetAccent,
        onPrimary: Colors.white,
        secondary: _carnetGold,
        tertiary: _carnetDeposit,
        surface: _carnetCard,
        onSurface: _carnetInk,
        outline: _carnetStrokeStrong,
        error: _carnetDanger,
      );

  return base.copyWith(
    colorScheme: scheme,
    scaffoldBackgroundColor: _carnetBg,
    dividerColor: _carnetStroke,
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      foregroundColor: _carnetInk,
      centerTitle: false,
      titleTextStyle: TextStyle(
        color: _carnetInk,
        fontWeight: FontWeight.w900,
        fontSize: 20,
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: _carnetCard,
      modalBackgroundColor: _carnetCard,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: _carnetCard,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: _carnetInk,
      behavior: SnackBarBehavior.floating,
      contentTextStyle: const TextStyle(
        color: Colors.white,
        fontWeight: FontWeight.w700,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: _carnetInk,
        backgroundColor: _carnetCard,
        side: const BorderSide(color: _carnetStrokeStrong),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        textStyle: const TextStyle(fontWeight: FontWeight.w800),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: _carnetAccent,
        textStyle: const TextStyle(fontWeight: FontWeight.w800),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: _carnetAccent,
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        textStyle: const TextStyle(fontWeight: FontWeight.w900),
      ),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: _carnetAccent,
    ),
  );
}

Widget _carnetScreenBackground({required Widget child}) {
  return Stack(
    children: [
      Positioned.fill(
        child: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFFFFFBF6), _carnetBg],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
          ),
        ),
      ),
      Positioned(
        top: -120,
        right: -40,
        child: _carnetBackgroundGlow(size: 260, color: _carnetAccent),
      ),
      Positioned(
        top: 240,
        left: -90,
        child: _carnetBackgroundGlow(size: 220, color: _carnetGold),
      ),
      Positioned(
        bottom: -140,
        right: -80,
        child: _carnetBackgroundGlow(size: 280, color: _carnetDeposit),
      ),
      child,
    ],
  );
}

Widget _carnetBackgroundGlow({required double size, required Color color}) {
  return IgnorePointer(
    child: Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [color.withValues(alpha: 0.14), color.withValues(alpha: 0.0)],
        ),
      ),
    ),
  );
}

enum _CarnetPlusEntryType { deposit, withdrawal }

enum _CarnetPlusVerificationMethod { pin, otp, qr }

enum _CarnetPlusLedgerFilter { all, deposit, withdrawal }

class _CarnetPlusAccount {
  final String customerName;
  final String accountNumber;
  final String phoneNumber;
  final double balanceHTG;
  final String pinHash;
  final String qrToken;
  final DateTime createdAt;
  final DateTime updatedAt;

  const _CarnetPlusAccount({
    required this.customerName,
    required this.accountNumber,
    required this.phoneNumber,
    required this.balanceHTG,
    required this.pinHash,
    required this.qrToken,
    required this.createdAt,
    required this.updatedAt,
  });

  _CarnetPlusAccount copyWith({
    String? customerName,
    String? accountNumber,
    String? phoneNumber,
    double? balanceHTG,
    String? pinHash,
    String? qrToken,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return _CarnetPlusAccount(
      customerName: customerName ?? this.customerName,
      accountNumber: accountNumber ?? this.accountNumber,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      balanceHTG: balanceHTG ?? this.balanceHTG,
      pinHash: pinHash ?? this.pinHash,
      qrToken: qrToken ?? this.qrToken,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'customerName': customerName,
      'accountNumber': accountNumber,
      'phoneNumber': phoneNumber,
      'balanceHTG': balanceHTG,
      'pinHash': pinHash,
      'qrToken': qrToken,
      'createdAt': createdAt.toUtc().toIso8601String(),
      'updatedAt': updatedAt.toUtc().toIso8601String(),
    };
  }

  static _CarnetPlusAccount? fromJson(Map<String, dynamic> raw) {
    final customerName = (raw['customerName'] ?? raw['customer_name'] ?? '')
        .toString()
        .trim();
    final accountNumber = (raw['accountNumber'] ?? raw['account_number'] ?? '')
        .toString()
        .trim();
    final phoneNumber =
        (raw['phoneNumber'] ?? raw['phone_number'] ?? raw['phone'] ?? '')
            .toString()
            .trim();
    final pinHash = (raw['pinHash'] ?? raw['pin_hash'] ?? '').toString().trim();
    final qrToken = (raw['qrToken'] ?? raw['qr_token'] ?? '').toString().trim();
    final createdAt = _carnetDateTimeFromRaw(
      raw['createdAt'] ?? raw['created_at'],
      tsRaw: raw['createdTs'] ?? raw['created_ts'],
    );
    final updatedAt = _carnetDateTimeFromRaw(
      raw['updatedAt'] ?? raw['updated_at'],
      tsRaw: raw['updatedTs'] ?? raw['updated_ts'],
    );

    if (customerName.isEmpty ||
        accountNumber.isEmpty ||
        phoneNumber.isEmpty ||
        createdAt == null ||
        updatedAt == null) {
      return null;
    }

    return _CarnetPlusAccount(
      customerName: customerName,
      accountNumber: accountNumber,
      phoneNumber: phoneNumber,
      balanceHTG: _carnetToDouble(raw['balanceHTG'] ?? raw['balance']),
      pinHash: pinHash,
      qrToken: qrToken,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }

  String get lookupBlob {
    return '$customerName $accountNumber $phoneNumber'.toLowerCase();
  }

  String get qrPayload {
    if (qrToken.trim().isNotEmpty) return qrToken.trim();
    return jsonEncode(<String, dynamic>{
      'scheme': 'carnetplus',
      'accountNumber': accountNumber,
      'customerName': customerName,
      'phoneNumber': phoneNumber,
    });
  }
}

class _CarnetPlusLedgerEntry {
  final String id;
  final String receiptNumber;
  final String currencyCode;
  final String accountNumber;
  final String customerName;
  final String phoneNumber;
  final _CarnetPlusEntryType type;
  final double amountHTG;
  final double balanceAfterHTG;
  final DateTime createdAt;
  final String agentName;
  final String resellerId;
  final String verificationMethod;
  final String verificationSummary;
  final String note;

  const _CarnetPlusLedgerEntry({
    required this.id,
    required this.receiptNumber,
    required this.currencyCode,
    required this.accountNumber,
    required this.customerName,
    required this.phoneNumber,
    required this.type,
    required this.amountHTG,
    required this.balanceAfterHTG,
    required this.createdAt,
    required this.agentName,
    required this.resellerId,
    required this.verificationMethod,
    required this.verificationSummary,
    required this.note,
  });

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'receiptNumber': receiptNumber,
      'currencyCode': currencyCode,
      'accountNumber': accountNumber,
      'customerName': customerName,
      'phoneNumber': phoneNumber,
      'type': type.name,
      'amountHTG': amountHTG,
      'balanceAfterHTG': balanceAfterHTG,
      'createdAt': createdAt.toUtc().toIso8601String(),
      'agentName': agentName,
      'resellerId': resellerId,
      'verificationMethod': verificationMethod,
      'verificationSummary': verificationSummary,
      'note': note,
    };
  }

  static _CarnetPlusLedgerEntry? fromJson(Map<String, dynamic> raw) {
    final id = (raw['id'] ?? raw['tx_ref'] ?? raw['receipt_no'] ?? '')
        .toString()
        .trim();
    final receiptNumber = (raw['receiptNumber'] ?? raw['receipt_no'] ?? id)
        .toString()
        .trim();
    final currencyCode =
        (raw['currencyCode'] ?? raw['currency'] ?? _carnetCurrency)
            .toString()
            .trim()
            .toUpperCase();
    final accountNumber = (raw['accountNumber'] ?? raw['account_number'] ?? '')
        .toString()
        .trim();
    final customerName =
        (raw['customerName'] ?? raw['customer_name'] ?? raw['customer'] ?? '')
            .toString()
            .trim();
    final phoneNumber =
        (raw['phoneNumber'] ?? raw['phone_number'] ?? raw['phone'] ?? '')
            .toString()
            .trim();
    final typeRaw = (raw['type'] ?? raw['entry_type'] ?? '')
        .toString()
        .trim()
        .toLowerCase();
    final createdAt = _carnetDateTimeFromRaw(
      raw['createdAt'] ?? raw['created_at'],
      tsRaw: raw['createdTs'] ?? raw['created_ts'],
    );
    final agentName = (raw['agentName'] ?? raw['actor_name'] ?? 'Agent')
        .toString()
        .trim();
    final resellerId = (raw['resellerId'] ?? raw['actor_reseller_id'] ?? '')
        .toString()
        .trim();

    if (id.isEmpty ||
        accountNumber.isEmpty ||
        createdAt == null ||
        agentName.isEmpty) {
      return null;
    }

    final type = switch (typeRaw) {
      'deposit' => _CarnetPlusEntryType.deposit,
      'withdrawal' => _CarnetPlusEntryType.withdrawal,
      _ => null,
    };
    if (type == null) return null;

    return _CarnetPlusLedgerEntry(
      id: id,
      receiptNumber: receiptNumber,
      currencyCode: currencyCode.isEmpty ? _carnetCurrency : currencyCode,
      accountNumber: accountNumber,
      customerName: customerName.isEmpty ? 'Client Carnet+' : customerName,
      phoneNumber: phoneNumber,
      type: type,
      amountHTG: _carnetToDouble(raw['amountHTG'] ?? raw['amount']),
      balanceAfterHTG: _carnetToDouble(
        raw['balanceAfterHTG'] ?? raw['balance_after'],
      ),
      createdAt: createdAt,
      agentName: agentName,
      resellerId: resellerId,
      verificationMethod:
          (raw['verificationMethod'] ?? raw['verification_mode'] ?? '')
              .toString()
              .trim(),
      verificationSummary:
          (raw['verificationSummary'] ?? raw['verification_ref'] ?? '')
              .toString()
              .trim(),
      note: (raw['note'] ?? '').toString().trim(),
    );
  }

  double get signedAmountHTG {
    return type == _CarnetPlusEntryType.deposit ? amountHTG : -amountHTG;
  }

  String get typeLabel {
    return type == _CarnetPlusEntryType.deposit ? 'Dépôt' : 'Retrait';
  }
}

class _CarnetPlusSnapshot {
  final List<_CarnetPlusAccount> accounts;
  final List<_CarnetPlusLedgerEntry> ledger;

  const _CarnetPlusSnapshot({required this.accounts, required this.ledger});

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'version': 1,
      'accounts': accounts.map((account) => account.toJson()).toList(),
      'ledger': ledger.map((entry) => entry.toJson()).toList(),
    };
  }

  static _CarnetPlusSnapshot empty() {
    return const _CarnetPlusSnapshot(accounts: [], ledger: []);
  }

  static _CarnetPlusSnapshot fromJson(Map<String, dynamic> raw) {
    final accounts = <_CarnetPlusAccount>[];
    final ledger = <_CarnetPlusLedgerEntry>[];

    final rawAccounts = raw['accounts'];
    if (rawAccounts is List) {
      for (final item in rawAccounts) {
        if (item is! Map) continue;
        final mapped = item.map(
          (key, value) => MapEntry(key.toString(), value),
        );
        final account = _CarnetPlusAccount.fromJson(mapped);
        if (account != null) accounts.add(account);
      }
    }

    final rawLedger = raw['ledger'];
    if (rawLedger is List) {
      for (final item in rawLedger) {
        if (item is! Map) continue;
        final mapped = item.map(
          (key, value) => MapEntry(key.toString(), value),
        );
        final entry = _CarnetPlusLedgerEntry.fromJson(mapped);
        if (entry != null) ledger.add(entry);
      }
    }

    accounts.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    ledger.sort((a, b) => b.createdAt.compareTo(a.createdAt));

    return _CarnetPlusSnapshot(accounts: accounts, ledger: ledger);
  }
}

class _CarnetPlusOperationResult {
  final _CarnetPlusAccount account;
  final _CarnetPlusLedgerEntry entry;

  const _CarnetPlusOperationResult({
    required this.account,
    required this.entry,
  });
}

class _CarnetPlusReconciliationRow {
  final DateTime day;
  final int transactionCount;
  final double depositsHTG;
  final double withdrawalsHTG;
  final double closingLiabilityHTG;

  const _CarnetPlusReconciliationRow({
    required this.day,
    required this.transactionCount,
    required this.depositsHTG,
    required this.withdrawalsHTG,
    required this.closingLiabilityHTG,
  });

  double get netCashHTG {
    return depositsHTG - withdrawalsHTG;
  }
}

class _CarnetPlusQrPayload {
  final String accountNumber;
  final String customerName;
  final String phoneNumber;

  const _CarnetPlusQrPayload({
    required this.accountNumber,
    required this.customerName,
    required this.phoneNumber,
  });
}

class _CarnetPlusStore {
  final String resellerId;
  final String agentName;
  static const String _apiBase = SezaBackendConfig.apiBase;
  static const Duration _timeout = Duration(seconds: 20);

  const _CarnetPlusStore(this.resellerId, this.agentName);

  String get _storageKey => 'carnet_plus_snapshot_v2_$resellerId';

  Uri _apiUri(String path, [Map<String, String>? query]) {
    final uri = Uri.parse('$_apiBase$path');
    return uri.replace(
      queryParameters: <String, String>{
        ...uri.queryParameters,
        if (query != null) ...query,
      },
    );
  }

  Future<_CarnetPlusSnapshot> _loadCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw == null || raw.trim().isEmpty) {
        return _CarnetPlusSnapshot.empty();
      }
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return _CarnetPlusSnapshot.empty();
      final mapped = decoded.map(
        (key, value) => MapEntry(key.toString(), value),
      );
      return _CarnetPlusSnapshot.fromJson(mapped);
    } catch (_) {
      return _CarnetPlusSnapshot.empty();
    }
  }

  Future<void> _saveCache(_CarnetPlusSnapshot snapshot) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_storageKey, jsonEncode(snapshot.toJson()));
  }

  Future<Map<String, dynamic>> _decodeResponse(
    http.Response response, {
    required String fallbackError,
  }) async {
    Map<String, dynamic> payload = const <String, dynamic>{};
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map) {
        payload = decoded.map((key, value) => MapEntry(key.toString(), value));
      }
    } catch (_) {}

    if (response.statusCode >= 200 && response.statusCode < 300) {
      return payload;
    }

    final message = (payload['error'] ?? payload['message'] ?? fallbackError)
        .toString()
        .trim();
    throw Exception(message.isEmpty ? fallbackError : message);
  }

  Future<Map<String, dynamic>> _getJson(
    List<String> endpoints, {
    Map<String, String>? query,
    required String fallbackError,
  }) async {
    Object? lastError;
    for (final endpoint in endpoints) {
      try {
        final response = await http
            .get(_apiUri(endpoint, query))
            .timeout(_timeout);
        return _decodeResponse(response, fallbackError: fallbackError);
      } catch (error) {
        lastError = error;
      }
    }
    throw Exception(
      lastError is Exception
          ? lastError.toString().replaceFirst('Exception: ', '')
          : fallbackError,
    );
  }

  Future<Map<String, dynamic>> _postJson(
    List<String> endpoints,
    Map<String, dynamic> body, {
    required String fallbackError,
  }) async {
    Object? lastError;
    final payload = jsonEncode(body);
    for (final endpoint in endpoints) {
      try {
        final response = await http
            .post(
              _apiUri(endpoint),
              headers: const <String, String>{
                'Content-Type': 'application/json',
              },
              body: payload,
            )
            .timeout(_timeout);
        return _decodeResponse(response, fallbackError: fallbackError);
      } catch (error) {
        lastError = error;
      }
    }
    throw Exception(
      lastError is Exception
          ? lastError.toString().replaceFirst('Exception: ', '')
          : fallbackError,
    );
  }

  Future<_CarnetPlusSnapshot> _loadRemote() async {
    final payload = await _getJson(
      const <String>[
        '/api/pos/carnet-plus/snapshot',
        '/api/reseller/carnet-plus/snapshot',
      ],
      query: <String, String>{
        'resellerId': resellerId,
        'agentName': agentName,
        'limit': '400',
      },
      fallbackError: 'Impossible de synchroniser Carnet+ avec le serveur.',
    );
    final snapshot = _CarnetPlusSnapshot.fromJson(<String, dynamic>{
      'accounts': payload['accounts'] ?? const <dynamic>[],
      'ledger': payload['ledger'] ?? const <dynamic>[],
    });
    await _saveCache(snapshot);
    return snapshot;
  }

  Future<_CarnetPlusSnapshot> load() async {
    try {
      return await _loadRemote();
    } catch (_) {
      return _loadCache();
    }
  }

  Future<void> save(_CarnetPlusSnapshot snapshot) async {
    await _saveCache(snapshot);
  }

  Future<_CarnetPlusOperationResult> deposit({
    String? accountNumber,
    String? customerName,
    String? phoneNumber,
    String? customerPin,
    required double amount,
    String note = '',
  }) async {
    final payload = await _postJson(
      const <String>[
        '/api/pos/carnet-plus/deposit',
        '/api/reseller/carnet-plus/deposit',
      ],
      <String, dynamic>{
        'resellerId': resellerId,
        'agentName': agentName,
        if (accountNumber != null && accountNumber.trim().isNotEmpty)
          'accountNumber': accountNumber.trim(),
        if (customerName != null && customerName.trim().isNotEmpty)
          'customerName': customerName.trim(),
        if (phoneNumber != null && phoneNumber.trim().isNotEmpty)
          'phone': phoneNumber.trim(),
        if (customerPin != null && customerPin.trim().isNotEmpty)
          'pin': customerPin.trim(),
        'amount': amount,
        'currency': _carnetCurrency,
        if (note.trim().isNotEmpty) 'note': note.trim(),
      },
      fallbackError: 'Impossible d’enregistrer le dépôt Carnet+.',
    );

    final accountRaw = (payload['account'] is Map)
        ? (payload['account'] as Map).map(
            (key, value) => MapEntry(key.toString(), value),
          )
        : <String, dynamic>{};
    final account = _CarnetPlusAccount.fromJson(accountRaw);
    final txBase = (payload['transaction'] is Map)
        ? (payload['transaction'] as Map).map(
            (key, value) => MapEntry(key.toString(), value),
          )
        : <String, dynamic>{};
    final entry = _CarnetPlusLedgerEntry.fromJson(<String, dynamic>{
      ...txBase,
      if (account != null) 'customer_name': account.customerName,
      if (account != null) 'phone': account.phoneNumber,
    });
    if (account == null || entry == null) {
      throw Exception('Réponse serveur Carnet+ invalide.');
    }
    unawaited(_loadRemote());
    return _CarnetPlusOperationResult(account: account, entry: entry);
  }

  Future<_CarnetPlusOperationResult> withdraw({
    required String accountNumber,
    required double amount,
    required _CarnetPlusVerificationMethod verificationMethod,
    String verificationValue = '',
    String note = '',
  }) async {
    final payload = await _postJson(
      const <String>[
        '/api/pos/carnet-plus/withdrawal',
        '/api/reseller/carnet-plus/withdrawal',
      ],
      <String, dynamic>{
        'resellerId': resellerId,
        'agentName': agentName,
        'accountNumber': accountNumber.trim(),
        'amount': amount,
        'currency': _carnetCurrency,
        'verificationMode': verificationMethod.name,
        if (verificationMethod == _CarnetPlusVerificationMethod.pin)
          'customerPin': verificationValue.trim()
        else
          'verificationRef': verificationValue.trim(),
        if (note.trim().isNotEmpty) 'note': note.trim(),
      },
      fallbackError: 'Impossible d’enregistrer le retrait Carnet+.',
    );

    final accountRaw = (payload['account'] is Map)
        ? (payload['account'] as Map).map(
            (key, value) => MapEntry(key.toString(), value),
          )
        : <String, dynamic>{};
    final account = _CarnetPlusAccount.fromJson(accountRaw);
    final txBase = (payload['transaction'] is Map)
        ? (payload['transaction'] as Map).map(
            (key, value) => MapEntry(key.toString(), value),
          )
        : <String, dynamic>{};
    final entry = _CarnetPlusLedgerEntry.fromJson(<String, dynamic>{
      ...txBase,
      if (account != null) 'customer_name': account.customerName,
      if (account != null) 'phone': account.phoneNumber,
    });
    if (account == null || entry == null) {
      throw Exception('Réponse serveur Carnet+ invalide.');
    }
    unawaited(_loadRemote());
    return _CarnetPlusOperationResult(account: account, entry: entry);
  }
}

double _carnetToDouble(dynamic value) {
  if (value is num) return value.toDouble();
  return double.tryParse((value ?? '').toString().trim()) ?? 0;
}

DateTime? _carnetDateTimeFromRaw(dynamic raw, {dynamic tsRaw}) {
  final iso = (raw ?? '').toString().trim();
  if (iso.isNotEmpty) {
    final parsed = DateTime.tryParse(iso);
    if (parsed != null) return parsed.toLocal();
  }
  final ts = tsRaw is num
      ? tsRaw.toInt()
      : int.tryParse((tsRaw ?? '').toString().trim());
  if (ts != null && ts > 0) {
    return DateTime.fromMillisecondsSinceEpoch(
      ts * 1000,
      isUtc: true,
    ).toLocal();
  }
  return null;
}

String _carnetDigitsOnly(String value) {
  return value.replaceAll(RegExp(r'\D'), '');
}

String _carnetNormalizePhone(String value) {
  var digits = _carnetDigitsOnly(value);
  if (digits.length == 8) digits = '509$digits';
  return digits;
}

bool _carnetPhoneLooksValid(String phone) {
  final digits = _carnetDigitsOnly(phone);
  return digits.length >= 8 && digits.length <= 15;
}

String _carnetVerificationLabel(String value) {
  final trimmed = value.trim();
  if (trimmed.isEmpty) return '';
  switch (trimmed.toLowerCase()) {
    case 'pin':
      return 'PIN client';
    case 'otp':
      return 'OTP client';
    case 'qr':
      return 'QR client';
    case 'cash':
    case 'especes':
    case 'espèces':
      return 'Espèces';
    default:
      return trimmed;
  }
}

String _carnetMoney(
  double amount, {
  bool withCurrency = true,
  bool compact = false,
}) {
  final raw = amount.toStringAsFixed(compact ? 0 : 2);
  return withCurrency ? '\$$raw' : raw;
}

String _carnetSignedMoney(double amount) {
  final abs = amount.abs().toStringAsFixed(2);
  return '${amount >= 0 ? '+' : '-'}\$$abs';
}

String _carnetReceiptBusinessName(String businessName, String resellerId) {
  final trimmed = businessName.trim();
  if (trimmed.isNotEmpty) return trimmed;
  final reseller = resellerId.trim();
  if (reseller.isNotEmpty) return reseller;
  return 'SezaPay Commerce';
}

String _carnetDate(DateTime value) {
  final local = value.toLocal();
  final dd = local.day.toString().padLeft(2, '0');
  final mm = local.month.toString().padLeft(2, '0');
  final yyyy = local.year.toString().padLeft(4, '0');
  return '$dd/$mm/$yyyy';
}

String _carnetDateTime(DateTime value) {
  final local = value.toLocal();
  final hh = local.hour.toString().padLeft(2, '0');
  final mm = local.minute.toString().padLeft(2, '0');
  return '${_carnetDate(local)} $hh:$mm';
}

String _carnetDayKey(DateTime value) {
  final local = value.toLocal();
  final yyyy = local.year.toString().padLeft(4, '0');
  final mm = local.month.toString().padLeft(2, '0');
  final dd = local.day.toString().padLeft(2, '0');
  return '$yyyy-$mm-$dd';
}

bool _carnetSameDay(DateTime left, DateTime right) {
  final a = left.toLocal();
  final b = right.toLocal();
  return a.year == b.year && a.month == b.month && a.day == b.day;
}

String _carnetMaskPhone(String phone) {
  final digits = _carnetDigitsOnly(phone);
  if (digits.length <= 4) return digits;
  final head = digits.substring(0, 3);
  final tail = digits.substring(digits.length - 4);
  return '$head•••$tail';
}

_CarnetPlusQrPayload? _carnetParseQrPayload(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return null;

  try {
    final decoded = jsonDecode(trimmed);
    if (decoded is Map) {
      final mapped = decoded.map(
        (key, value) => MapEntry(key.toString(), value),
      );
      final accountNumber =
          (mapped['accountNumber'] ??
                  mapped['account_number'] ??
                  mapped['account'] ??
                  '')
              .toString()
              .trim();
      final customerName =
          (mapped['customerName'] ?? mapped['customer_name'] ?? '')
              .toString()
              .trim();
      final phoneNumber =
          (mapped['phoneNumber'] ?? mapped['phone_number'] ?? '')
              .toString()
              .trim();
      if (accountNumber.isNotEmpty ||
          customerName.isNotEmpty ||
          phoneNumber.isNotEmpty) {
        return _CarnetPlusQrPayload(
          accountNumber: accountNumber,
          customerName: customerName,
          phoneNumber: phoneNumber,
        );
      }
    }
  } catch (_) {}

  if (trimmed.startsWith('carnetplus:')) {
    final accountNumber = trimmed.substring('carnetplus:'.length).trim();
    if (accountNumber.isEmpty) return null;
    return _CarnetPlusQrPayload(
      accountNumber: accountNumber,
      customerName: '',
      phoneNumber: '',
    );
  }

  return _CarnetPlusQrPayload(
    accountNumber: trimmed,
    customerName: '',
    phoneNumber: '',
  );
}

List<_CarnetPlusReconciliationRow> _carnetReconciliationRows(
  List<_CarnetPlusLedgerEntry> ledger,
) {
  final chronological = List<_CarnetPlusLedgerEntry>.from(ledger)
    ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
  final byDay = <String, _CarnetPlusReconciliationRow>{};
  var liability = 0.0;

  for (final entry in chronological) {
    liability += entry.signedAmountHTG;
    final key = _carnetDayKey(entry.createdAt);
    final current =
        byDay[key] ??
        _CarnetPlusReconciliationRow(
          day: DateTime(
            entry.createdAt.year,
            entry.createdAt.month,
            entry.createdAt.day,
          ),
          transactionCount: 0,
          depositsHTG: 0,
          withdrawalsHTG: 0,
          closingLiabilityHTG: 0,
        );

    byDay[key] = _CarnetPlusReconciliationRow(
      day: current.day,
      transactionCount: current.transactionCount + 1,
      depositsHTG:
          current.depositsHTG +
          (entry.type == _CarnetPlusEntryType.deposit ? entry.amountHTG : 0),
      withdrawalsHTG:
          current.withdrawalsHTG +
          (entry.type == _CarnetPlusEntryType.withdrawal ? entry.amountHTG : 0),
      closingLiabilityHTG: liability,
    );
  }

  final rows = byDay.values.toList()..sort((a, b) => b.day.compareTo(a.day));
  return rows;
}

InputDecoration _carnetFieldDecoration(
  String label, {
  String? hintText,
  Widget? suffixIcon,
  String? helperText,
}) {
  return InputDecoration(
    labelText: label,
    hintText: hintText,
    helperText: helperText,
    helperStyle: const TextStyle(color: _carnetMuted),
    labelStyle: const TextStyle(
      color: _carnetMuted,
      fontWeight: FontWeight.w700,
    ),
    hintStyle: TextStyle(
      color: _carnetMuted.withValues(alpha: 0.72),
      fontWeight: FontWeight.w700,
    ),
    suffixIcon: suffixIcon,
    filled: true,
    fillColor: _carnetCardAlt,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: _carnetStroke),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: _carnetAccent, width: 1.5),
    ),
    errorBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: _carnetDanger),
    ),
    focusedErrorBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: _carnetDanger, width: 1.5),
    ),
  );
}

Widget _carnetPanel({
  required Widget child,
  EdgeInsetsGeometry padding = const EdgeInsets.all(14),
  Color? color,
  Gradient? gradient,
}) {
  return Container(
    padding: padding,
    decoration: BoxDecoration(
      color: gradient == null ? (color ?? _carnetCard) : null,
      gradient: gradient,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: _carnetStroke),
      boxShadow: const [
        BoxShadow(
          color: Color(0x120F172A),
          blurRadius: 28,
          offset: Offset(0, 16),
        ),
      ],
    ),
    child: child,
  );
}

Widget _carnetStatusBadge(
  String label, {
  Color tone = _carnetAccent,
  IconData? icon,
}) {
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(
      color: tone.withValues(alpha: 0.10),
      borderRadius: BorderRadius.circular(999),
      border: Border.all(color: tone.withValues(alpha: 0.24)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Icon(icon, size: 14, color: tone),
          const SizedBox(width: 6),
        ],
        Text(
          label.toUpperCase(),
          style: TextStyle(
            color: tone,
            fontWeight: FontWeight.w900,
            fontSize: 11,
            letterSpacing: 0.35,
          ),
        ),
      ],
    ),
  );
}

Widget _carnetSectionHeading({
  required String eyebrow,
  required String title,
  String? subtitle,
  Widget? trailing,
}) {
  return Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              eyebrow.toUpperCase(),
              style: const TextStyle(
                color: _carnetMuted,
                fontWeight: FontWeight.w900,
                fontSize: 11,
                letterSpacing: 0.55,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              title,
              style: const TextStyle(
                color: _carnetInk,
                fontWeight: FontWeight.w900,
                fontSize: 20,
              ),
            ),
            if ((subtitle ?? '').trim().isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                subtitle!,
                style: const TextStyle(
                  color: _carnetMuted,
                  fontWeight: FontWeight.w700,
                  height: 1.45,
                ),
              ),
            ],
          ],
        ),
      ),
      if (trailing != null) ...[const SizedBox(width: 12), trailing],
    ],
  );
}

Widget _carnetDataTile(
  String label,
  String value, {
  Color labelColor = _carnetMuted,
  Color valueColor = _carnetInk,
  Color borderColor = _carnetStroke,
  Color backgroundColor = _carnetCardAlt,
  IconData? icon,
}) {
  return Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: backgroundColor,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: borderColor),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            if (icon != null) ...[
              Icon(icon, size: 14, color: labelColor),
              const SizedBox(width: 6),
            ],
            Expanded(
              child: Text(
                label.toUpperCase(),
                style: TextStyle(
                  color: labelColor,
                  fontWeight: FontWeight.w900,
                  fontSize: 11,
                  letterSpacing: 0.45,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          value.trim().isEmpty ? '—' : value.trim(),
          style: TextStyle(
            color: valueColor,
            fontWeight: FontWeight.w900,
            fontSize: 13,
          ),
        ),
      ],
    ),
  );
}

Future<void> _showCarnetQrSheet(
  BuildContext context,
  _CarnetPlusAccount account,
) async {
  await showModalBottomSheet<void>(
    context: context,
    backgroundColor: _carnetCard,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (sheetContext) {
      return SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'QR Carnet+',
                style: TextStyle(
                  color: _carnetInk,
                  fontWeight: FontWeight.w900,
                  fontSize: 18,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                account.customerName,
                style: const TextStyle(
                  color: _carnetMuted,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 16),
              Center(
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: QrImageView(
                    data: account.qrPayload,
                    size: 220,
                    backgroundColor: Colors.white,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Compte: ${account.accountNumber}',
                style: const TextStyle(
                  color: _carnetInk,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Téléphone: ${account.phoneNumber}',
                style: const TextStyle(
                  color: _carnetMuted,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

Future<_CarnetPlusAccount?> _showCarnetAccountPicker(
  BuildContext context, {
  required List<_CarnetPlusAccount> accounts,
  required String title,
}) async {
  final queryController = TextEditingController();
  var query = '';

  final picked = await showModalBottomSheet<_CarnetPlusAccount>(
    context: context,
    isScrollControlled: true,
    backgroundColor: _carnetCard,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (sheetContext) {
      return StatefulBuilder(
        builder: (stateContext, setState) {
          final q = query.trim().toLowerCase();
          final filtered = q.isEmpty
              ? accounts
              : accounts.where((account) {
                  return account.lookupBlob.contains(q);
                }).toList();

          return SafeArea(
            top: false,
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                18,
                16,
                18,
                18 + MediaQuery.of(sheetContext).viewInsets.bottom,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: _carnetInk,
                      fontWeight: FontWeight.w900,
                      fontSize: 18,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: queryController,
                    onChanged: (value) => setState(() => query = value),
                    style: const TextStyle(
                      color: _carnetInk,
                      fontWeight: FontWeight.w700,
                    ),
                    decoration: _carnetFieldDecoration(
                      'Recherche',
                      hintText: 'Nom, téléphone ou numéro de compte',
                      suffixIcon: const Icon(
                        Icons.search_rounded,
                        color: _carnetAccent,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (filtered.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Text(
                        'Aucun compte trouvé.',
                        style: TextStyle(
                          color: _carnetMuted.withValues(alpha: 0.94),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    )
                  else
                    Flexible(
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: filtered.length,
                        separatorBuilder: (context, index) =>
                            const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final account = filtered[index];
                          return InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onTap: () => Navigator.pop(sheetContext, account),
                            child: _carnetPanel(
                              color: _carnetCard,
                              child: Row(
                                children: [
                                  Container(
                                    width: 42,
                                    height: 42,
                                    decoration: BoxDecoration(
                                      color: _carnetAccent.withValues(
                                        alpha: 0.12,
                                      ),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: const Icon(
                                      Icons.account_balance_wallet_rounded,
                                      color: _carnetAccent,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          account.customerName,
                                          style: const TextStyle(
                                            color: _carnetInk,
                                            fontWeight: FontWeight.w900,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          '${account.accountNumber} • ${_carnetMaskPhone(account.phoneNumber)}',
                                          style: const TextStyle(
                                            color: _carnetMuted,
                                            fontWeight: FontWeight.w700,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    _carnetMoney(account.balanceHTG),
                                    style: const TextStyle(
                                      color: _carnetInk,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      );
    },
  );

  queryController.dispose();
  return picked;
}

Future<void> _printCarnetReceipt(
  BuildContext context, {
  required _CarnetPlusLedgerEntry entry,
  required String businessName,
}) async {
  try {
    final doc = pw.Document();
    final receiptBusinessName = _carnetReceiptBusinessName(
      businessName,
      entry.resellerId,
    );
    final amountLabel = entry.type == _CarnetPlusEntryType.deposit
        ? '+${_carnetMoney(entry.amountHTG)}'
        : '-${_carnetMoney(entry.amountHTG)}';
    final verificationMethodLabel = _carnetVerificationLabel(
      entry.verificationMethod,
    );
    final verificationText = entry.verificationSummary.trim().isNotEmpty
        ? verificationMethodLabel.isEmpty
              ? entry.verificationSummary
              : '$verificationMethodLabel • ${entry.verificationSummary}'
        : verificationMethodLabel;
    final qrData = jsonEncode(<String, dynamic>{
      'id': entry.id,
      'receiptNumber': entry.receiptNumber,
      'accountNumber': entry.accountNumber,
      'type': entry.type.name,
      'amount': entry.amountHTG,
      'balanceAfter': entry.balanceAfterHTG,
      'currency': entry.currencyCode,
      'createdAt': entry.createdAt.toUtc().toIso8601String(),
    });
    final haitiBlue = pdf.PdfColor.fromHex('#123C73');
    final haitiBlueSoft = pdf.PdfColor.fromHex('#DCE7FB');
    final haitiRed = pdf.PdfColor.fromHex('#C6252C');
    final orange = pdf.PdfColor.fromHex('#F28C28');
    final orangeSoft = pdf.PdfColor.fromHex('#FDE9D2');
    final ink = pdf.PdfColor.fromHex('#1D2939');
    final muted = pdf.PdfColor.fromHex('#6B7280');
    final line = pdf.PdfColor.fromHex('#E7D7C6');
    final paper = pdf.PdfColor.fromHex('#FFF9F3');

    pw.Widget buildCopy({required String copyLabel, required String footer}) {
      final operationLabel = entry.type == _CarnetPlusEntryType.deposit
          ? 'Dépôt Carnet+ au guichet'
          : 'Retrait Carnet+ au guichet';
      final currencyLabel = entry.currencyCode.trim().isEmpty
          ? _carnetCurrency
          : entry.currencyCode.trim().toUpperCase();

      pw.Widget flagBadge() {
        return pw.Container(
          width: 52,
          height: 34,
          decoration: pw.BoxDecoration(
            borderRadius: pw.BorderRadius.circular(7),
            border: pw.Border.all(color: pdf.PdfColors.white, width: 0.8),
            color: pdf.PdfColors.white,
          ),
          child: pw.Stack(
            children: [
              pw.Column(
                children: [
                  pw.Expanded(child: pw.Container(color: haitiBlue)),
                  pw.Expanded(child: pw.Container(color: haitiRed)),
                ],
              ),
              pw.Center(
                child: pw.Container(
                  width: 16,
                  height: 12,
                  decoration: pw.BoxDecoration(
                    color: pdf.PdfColors.white,
                    borderRadius: pw.BorderRadius.circular(2),
                    border: pw.Border.all(color: orangeSoft, width: 0.4),
                  ),
                ),
              ),
            ],
          ),
        );
      }

      pw.Widget metaCell(
        String label,
        String value, {
        pdf.PdfColor valueColor = pdf.PdfColors.black,
        bool emphasize = false,
      }) {
        return pw.Container(
          padding: const pw.EdgeInsets.symmetric(horizontal: 9, vertical: 9),
          decoration: pw.BoxDecoration(
            color: pdf.PdfColors.white,
            borderRadius: pw.BorderRadius.circular(8),
            border: pw.Border.all(color: line, width: 0.8),
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                label,
                style: pw.TextStyle(
                  fontSize: 7.2,
                  color: muted,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.SizedBox(height: 4),
              pw.Text(
                value.trim().isEmpty ? '—' : value.trim(),
                style: pw.TextStyle(
                  fontSize: emphasize ? 12.2 : 9.3,
                  color: valueColor,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ],
          ),
        );
      }

      pw.Widget detailRow(
        String label,
        String value, {
        pdf.PdfColor valueColor = pdf.PdfColors.black,
      }) {
        return pw.Padding(
          padding: const pw.EdgeInsets.only(bottom: 7),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                label,
                style: pw.TextStyle(
                  fontSize: 7.3,
                  color: muted,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.SizedBox(height: 3),
              pw.Text(
                value.trim().isEmpty ? '—' : value.trim(),
                style: pw.TextStyle(
                  fontSize: 9.6,
                  color: valueColor,
                  fontWeight: pw.FontWeight.bold,
                  lineSpacing: 1.7,
                ),
              ),
            ],
          ),
        );
      }

      pw.Widget sectionCard({
        required String title,
        required List<pw.Widget> children,
        required pdf.PdfColor tone,
        pdf.PdfColor background = pdf.PdfColors.white,
      }) {
        return pw.Container(
          width: double.infinity,
          padding: const pw.EdgeInsets.all(11),
          decoration: pw.BoxDecoration(
            color: background,
            borderRadius: pw.BorderRadius.circular(10),
            border: pw.Border.all(color: line, width: 0.85),
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Row(
                children: [
                  pw.Container(
                    width: 4,
                    height: 14,
                    decoration: pw.BoxDecoration(
                      color: tone,
                      borderRadius: pw.BorderRadius.circular(99),
                    ),
                  ),
                  pw.SizedBox(width: 6),
                  pw.Text(
                    title,
                    style: pw.TextStyle(
                      fontSize: 8,
                      color: tone,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                ],
              ),
              pw.SizedBox(height: 8),
              ...children,
            ],
          ),
        );
      }

      pw.Widget summaryTile(
        String label,
        String value, {
        required pdf.PdfColor tone,
        bool strong = false,
      }) {
        return pw.Container(
          width: double.infinity,
          padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          decoration: pw.BoxDecoration(
            color: pdf.PdfColors.white,
            borderRadius: pw.BorderRadius.circular(9),
            border: pw.Border.all(color: tone, width: 0.95),
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                label,
                style: pw.TextStyle(
                  fontSize: 7.3,
                  color: tone,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.SizedBox(height: 4),
              pw.Text(
                value.trim().isEmpty ? '—' : value.trim(),
                style: pw.TextStyle(
                  fontSize: strong ? 13 : 9.7,
                  color: ink,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ],
          ),
        );
      }

      return pw.Container(
        decoration: pw.BoxDecoration(
          color: paper,
          borderRadius: pw.BorderRadius.circular(12),
          border: pw.Border.all(color: line, width: 1),
        ),
        child: pw.Column(
          children: [
            pw.Container(
              padding: const pw.EdgeInsets.fromLTRB(16, 14, 16, 12),
              decoration: pw.BoxDecoration(
                color: haitiBlue,
                borderRadius: const pw.BorderRadius.vertical(
                  top: pw.Radius.circular(11),
                ),
              ),
              child: pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Expanded(
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          'CARNET+ | SERVICE DE CAISSE',
                          style: pw.TextStyle(
                            fontSize: 7.8,
                            color: orangeSoft,
                            fontWeight: pw.FontWeight.bold,
                            letterSpacing: 0.5,
                          ),
                        ),
                        pw.SizedBox(height: 4),
                        pw.Text(
                          'REÇU OPÉRATIONNEL',
                          style: pw.TextStyle(
                            fontSize: 18,
                            color: pdf.PdfColors.white,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                        pw.SizedBox(height: 3),
                        pw.Text(
                          'Format inspiré des reçus bancaires professionnels',
                          style: pw.TextStyle(
                            fontSize: 8.8,
                            color: haitiBlueSoft,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                  pw.SizedBox(width: 10),
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      flagBadge(),
                      pw.SizedBox(height: 8),
                      pw.Container(
                        padding: const pw.EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 5,
                        ),
                        decoration: pw.BoxDecoration(
                          color: orange,
                          borderRadius: pw.BorderRadius.circular(999),
                        ),
                        child: pw.Text(
                          copyLabel,
                          style: pw.TextStyle(
                            fontSize: 7.2,
                            color: pdf.PdfColors.white,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            pw.Row(
              children: [
                pw.Expanded(
                  flex: 6,
                  child: pw.Container(height: 4, color: haitiBlue),
                ),
                pw.Expanded(
                  flex: 1,
                  child: pw.Container(height: 4, color: pdf.PdfColors.white),
                ),
                pw.Expanded(
                  flex: 5,
                  child: pw.Container(height: 4, color: haitiRed),
                ),
                pw.Expanded(
                  flex: 4,
                  child: pw.Container(height: 4, color: orange),
                ),
              ],
            ),
            pw.Expanded(
              child: pw.Stack(
                children: [
                  pw.Positioned(
                    top: 34,
                    right: 22,
                    child: pw.Opacity(
                      opacity: 0.05,
                      child: pw.Transform.rotate(
                        angle: -0.22,
                        child: pw.Text(
                          'HT',
                          style: pw.TextStyle(
                            fontSize: 88,
                            color: orange,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ),
                  pw.Padding(
                    padding: const pw.EdgeInsets.fromLTRB(16, 14, 16, 14),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Row(
                          children: [
                            pw.Expanded(
                              child: metaCell('N° REÇU', entry.receiptNumber),
                            ),
                            pw.SizedBox(width: 7),
                            pw.Expanded(
                              child: metaCell(
                                'DATE / HEURE',
                                _carnetDateTime(entry.createdAt),
                              ),
                            ),
                            pw.SizedBox(width: 7),
                            pw.Expanded(
                              child: metaCell('OPÉRATION', entry.typeLabel),
                            ),
                            pw.SizedBox(width: 7),
                            pw.Expanded(child: metaCell('CANAL', 'Guichet')),
                            pw.SizedBox(width: 7),
                            pw.Expanded(
                              child: metaCell(
                                'MONTANT',
                                amountLabel,
                                valueColor: orange,
                                emphasize: true,
                              ),
                            ),
                          ],
                        ),
                        pw.SizedBox(height: 11),
                        pw.Row(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            pw.Expanded(
                              flex: 7,
                              child: pw.Column(
                                children: [
                                  sectionCard(
                                    title: 'IDENTITÉ CLIENT',
                                    tone: haitiBlue,
                                    children: [
                                      detailRow(
                                        'Nom complet',
                                        entry.customerName,
                                      ),
                                      detailRow(
                                        'Téléphone',
                                        entry.phoneNumber.isEmpty
                                            ? 'Téléphone indisponible'
                                            : entry.phoneNumber,
                                      ),
                                      detailRow(
                                        'Compte Carnet+',
                                        entry.accountNumber,
                                      ),
                                      detailRow(
                                        'Nature opération',
                                        operationLabel,
                                      ),
                                    ],
                                  ),
                                  pw.SizedBox(height: 9),
                                  sectionCard(
                                    title: 'TRAITEMENT CAISSE',
                                    tone: orange,
                                    children: [
                                      detailRow(
                                        'Commerce / agence',
                                        receiptBusinessName,
                                      ),
                                      detailRow(
                                        'Agent de caisse',
                                        entry.agentName,
                                      ),
                                      detailRow('Référence système', entry.id),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            pw.SizedBox(width: 10),
                            pw.Expanded(
                              flex: 5,
                              child: pw.Column(
                                children: [
                                  sectionCard(
                                    title: 'SYNTHÈSE FINANCIÈRE',
                                    tone: orange,
                                    background: orangeSoft,
                                    children: [
                                      summaryTile(
                                        'SOLDE APRÈS OPÉRATION',
                                        _carnetMoney(entry.balanceAfterHTG),
                                        tone: orange,
                                        strong: true,
                                      ),
                                      pw.SizedBox(height: 7),
                                      summaryTile(
                                        'MODE DE VÉRIFICATION',
                                        verificationText.isEmpty
                                            ? 'Espèces'
                                            : verificationText,
                                        tone: haitiBlue,
                                      ),
                                      pw.SizedBox(height: 7),
                                      summaryTile(
                                        'DEVISE / SUPPORT',
                                        '$currencyLabel • Reçu électronique',
                                        tone: haitiRed,
                                      ),
                                    ],
                                  ),
                                  pw.SizedBox(height: 9),
                                  sectionCard(
                                    title: 'VALIDATION',
                                    tone: haitiRed,
                                    children: [
                                      detailRow(
                                        'Statut',
                                        'Opération enregistrée et validée',
                                        valueColor: haitiRed,
                                      ),
                                      detailRow('Diffusion', footer),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        if (entry.note.trim().isNotEmpty) ...[
                          pw.SizedBox(height: 9),
                          sectionCard(
                            title: 'OBSERVATION',
                            tone: orange,
                            background: pdf.PdfColors.white,
                            children: [detailRow('Note interne', entry.note)],
                          ),
                        ],
                        pw.Spacer(),
                        pw.Container(height: 1, color: line),
                        pw.SizedBox(height: 9),
                        pw.Row(
                          crossAxisAlignment: pw.CrossAxisAlignment.end,
                          children: [
                            pw.Expanded(
                              child: pw.Column(
                                crossAxisAlignment: pw.CrossAxisAlignment.start,
                                children: [
                                  pw.Text(
                                    'Document généré électroniquement | ${entry.receiptNumber}',
                                    style: pw.TextStyle(
                                      fontSize: 8.6,
                                      color: ink,
                                      fontWeight: pw.FontWeight.bold,
                                    ),
                                  ),
                                  pw.SizedBox(height: 3),
                                  pw.Text(
                                    'Présentez ce reçu pour toute vérification ou rapprochement ultérieur.',
                                    style: pw.TextStyle(
                                      fontSize: 7.7,
                                      color: muted,
                                      fontWeight: pw.FontWeight.bold,
                                    ),
                                  ),
                                  pw.SizedBox(height: 12),
                                  pw.Row(
                                    children: [
                                      pw.Expanded(
                                        child: pw.Column(
                                          crossAxisAlignment:
                                              pw.CrossAxisAlignment.start,
                                          children: [
                                            pw.Container(
                                              height: 1,
                                              color: line,
                                            ),
                                            pw.SizedBox(height: 4),
                                            pw.Text(
                                              'Signature agent autorisé',
                                              style: pw.TextStyle(
                                                fontSize: 7.6,
                                                color: muted,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      pw.SizedBox(width: 16),
                                      pw.Expanded(
                                        child: pw.Column(
                                          crossAxisAlignment:
                                              pw.CrossAxisAlignment.start,
                                          children: [
                                            pw.Container(
                                              height: 1,
                                              color: line,
                                            ),
                                            pw.SizedBox(height: 4),
                                            pw.Text(
                                              'Visa client',
                                              style: pw.TextStyle(
                                                fontSize: 7.6,
                                                color: muted,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            pw.SizedBox(width: 12),
                            pw.Container(
                              padding: const pw.EdgeInsets.all(6),
                              decoration: pw.BoxDecoration(
                                color: pdf.PdfColors.white,
                                borderRadius: pw.BorderRadius.circular(10),
                                border: pw.Border.all(color: line, width: 0.85),
                              ),
                              child: pw.BarcodeWidget(
                                barcode: pw.Barcode.qrCode(),
                                data: qrData,
                                width: 62,
                                height: 62,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    doc.addPage(
      pw.Page(
        pageFormat: pdf.PdfPageFormat.a6.landscape,
        margin: const pw.EdgeInsets.all(16),
        build: (_) => buildCopy(
          copyLabel: 'EXEMPLAIRE CLIENT',
          footer: 'À remettre au client',
        ),
      ),
    );
    doc.addPage(
      pw.Page(
        pageFormat: pdf.PdfPageFormat.a6.landscape,
        margin: const pw.EdgeInsets.all(16),
        build: (_) => buildCopy(
          copyLabel: 'EXEMPLAIRE CAISSE',
          footer: 'Archive commerce / caisse',
        ),
      ),
    );

    final bytes = await doc.save();
    await Printing.layoutPdf(
      name: 'carnet_plus_${entry.receiptNumber}.pdf',
      onLayout: (_) async => bytes,
    );
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Impossible d'imprimer le reçu.")),
      );
    }
  }
}

class _CarnetPlusScannerPage extends StatefulWidget {
  final String title;
  final String hint;

  const _CarnetPlusScannerPage({required this.title, required this.hint});

  @override
  State<_CarnetPlusScannerPage> createState() => _CarnetPlusScannerPageState();
}

class _CarnetPlusScannerPageState extends State<_CarnetPlusScannerPage> {
  late final MobileScannerController _scannerController;
  late final AudioPlayer _scanClickPlayer;
  bool _didReturnCode = false;
  bool _torchEnabled = false;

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
        title: Text(widget.title),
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
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: _carnetAccent, width: 3),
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
              child: Text(
                widget.hint,
                textAlign: TextAlign.center,
                style: const TextStyle(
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

class CarnetPlusScreen extends StatefulWidget {
  final String resellerId;
  final String agentName;
  final String businessName;

  const CarnetPlusScreen({
    super.key,
    required this.resellerId,
    required this.agentName,
    this.businessName = '',
  });

  @override
  State<CarnetPlusScreen> createState() => _CarnetPlusScreenState();
}

class _CarnetPlusScreenState extends State<CarnetPlusScreen> {
  late final _CarnetPlusStore _store;
  _CarnetPlusSnapshot _snapshot = _CarnetPlusSnapshot.empty();
  bool _loading = true;
  String _businessName = '';

  @override
  void initState() {
    super.initState();
    _store = _CarnetPlusStore(widget.resellerId, widget.agentName);
    _businessName = widget.businessName.trim();
    unawaited(_loadSnapshot());
    if (_businessName.isEmpty) {
      unawaited(_loadBusinessName());
    }
  }

  Future<void> _loadBusinessName() async {
    try {
      final uri = Uri.parse(
        '${_CarnetPlusStore._apiBase}/api/reseller/profile?resellerId=${Uri.encodeComponent(widget.resellerId)}',
      );
      final response = await http.get(uri).timeout(const Duration(seconds: 12));
      final decoded = jsonDecode(response.body);
      if (response.statusCode != 200 || decoded is! Map) return;
      final rawProfile = decoded['profile'];
      if (rawProfile is! Map) return;
      final profile = rawProfile.map(
        (key, value) => MapEntry(key.toString(), value),
      );
      final businessName =
          (profile['business_name'] ?? profile['businessName'] ?? '')
              .toString()
              .trim();
      if (!mounted || businessName.isEmpty) return;
      setState(() => _businessName = businessName);
    } catch (_) {}
  }

  String get _receiptBusinessName {
    return _carnetReceiptBusinessName(_businessName, widget.resellerId);
  }

  Future<void> _loadSnapshot() async {
    final snapshot = await _store.load();
    if (!mounted) return;
    setState(() {
      _snapshot = snapshot;
      _loading = false;
    });
  }

  double get _totalHeldHTG {
    return _snapshot.accounts.fold<double>(
      0,
      (total, account) => total + account.balanceHTG,
    );
  }

  double get _todayDepositsHTG {
    final today = DateTime.now();
    return _snapshot.ledger.fold<double>(0, (total, entry) {
      if (!_carnetSameDay(entry.createdAt, today) ||
          entry.type != _CarnetPlusEntryType.deposit) {
        return total;
      }
      return total + entry.amountHTG;
    });
  }

  double get _todayWithdrawalsHTG {
    final today = DateTime.now();
    return _snapshot.ledger.fold<double>(0, (total, entry) {
      if (!_carnetSameDay(entry.createdAt, today) ||
          entry.type != _CarnetPlusEntryType.withdrawal) {
        return total;
      }
      return total + entry.amountHTG;
    });
  }

  _CarnetPlusReconciliationRow? get _todayReconciliation {
    final today = DateTime.now();
    final rows = _carnetReconciliationRows(_snapshot.ledger);
    for (final row in rows) {
      if (_carnetSameDay(row.day, today)) return row;
    }
    return null;
  }

  Future<void> _openDeposit() async {
    final result = await Navigator.push<_CarnetPlusOperationResult>(
      context,
      MaterialPageRoute(
        builder: (_) => _CarnetPlusDepositScreen(
          resellerId: widget.resellerId,
          agentName: widget.agentName,
          businessName: _receiptBusinessName,
          accounts: _snapshot.accounts,
        ),
      ),
    );

    if (result == null) return;
    await _loadSnapshot();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Dépôt enregistré pour ${result.account.customerName} • ${_carnetMoney(result.entry.amountHTG)}',
        ),
      ),
    );
  }

  Future<void> _openWithdrawal() async {
    final result = await Navigator.push<_CarnetPlusOperationResult>(
      context,
      MaterialPageRoute(
        builder: (_) => _CarnetPlusWithdrawalScreen(
          resellerId: widget.resellerId,
          agentName: widget.agentName,
          businessName: _receiptBusinessName,
          accounts: _snapshot.accounts,
        ),
      ),
    );

    if (result == null) return;
    await _loadSnapshot();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Retrait validé pour ${result.account.customerName} • ${_carnetMoney(result.entry.amountHTG)}',
        ),
      ),
    );
  }

  Future<void> _openLedger() async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => _CarnetPlusLedgerScreen(
          resellerId: widget.resellerId,
          agentName: widget.agentName,
          businessName: _receiptBusinessName,
        ),
      ),
    );
    await _loadSnapshot();
  }

  Widget _metricTile({
    required String label,
    required String value,
    required String detail,
    required IconData icon,
    Color tone = _carnetAccent,
  }) {
    return _carnetPanel(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: tone.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: tone.withValues(alpha: 0.18)),
            ),
            child: Icon(icon, color: tone),
          ),
          const SizedBox(height: 14),
          Text(
            label,
            style: const TextStyle(
              color: _carnetMuted,
              fontWeight: FontWeight.w800,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: const TextStyle(
              color: _carnetInk,
              fontWeight: FontWeight.w900,
              fontSize: 20,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            detail,
            style: const TextStyle(
              color: _carnetMuted,
              fontWeight: FontWeight.w700,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  Widget _actionTile({
    required String title,
    required String subtitle,
    required IconData icon,
    required String tag,
    required Color tone,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: _carnetPanel(
        padding: const EdgeInsets.all(16),
        gradient: LinearGradient(
          colors: [tone.withValues(alpha: 0.08), _carnetCard],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        child: Row(
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: tone.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: tone.withValues(alpha: 0.22)),
              ),
              child: Icon(icon, color: tone),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _carnetStatusBadge(tag, tone: tone),
                  const SizedBox(height: 10),
                  Text(
                    title,
                    style: const TextStyle(
                      color: _carnetInk,
                      fontWeight: FontWeight.w900,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      color: _carnetMuted,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: tone),
          ],
        ),
      ),
    );
  }

  Widget _accountCard(_CarnetPlusAccount account) {
    return _carnetPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _carnetStatusBadge(
                      'Compte client',
                      tone: _carnetInfo,
                      icon: Icons.shield_outlined,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      account.customerName,
                      style: const TextStyle(
                        color: _carnetInk,
                        fontWeight: FontWeight.w900,
                        fontSize: 17,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Dernière mise à jour ${_carnetDateTime(account.updatedAt)}',
                      style: const TextStyle(
                        color: _carnetMuted,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  const Text(
                    'Solde disponible',
                    style: TextStyle(
                      color: _carnetMuted,
                      fontWeight: FontWeight.w800,
                      fontSize: 11,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _carnetMoney(account.balanceHTG),
                    style: const TextStyle(
                      color: _carnetAccent,
                      fontWeight: FontWeight.w900,
                      fontSize: 20,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _carnetDataTile(
                  'Numéro de compte',
                  account.accountNumber,
                  labelColor: _carnetGold,
                  borderColor: _carnetGold.withValues(alpha: 0.22),
                  icon: Icons.credit_card_rounded,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _carnetDataTile(
                  'Téléphone',
                  _carnetMaskPhone(account.phoneNumber),
                  icon: Icons.call_rounded,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              TextButton.icon(
                onPressed: () => _showCarnetQrSheet(context, account),
                icon: const Icon(Icons.qr_code_2_rounded),
                label: const Text('Afficher QR'),
              ),
              const Spacer(),
              _carnetStatusBadge(
                'Synchronisé',
                tone: _carnetDeposit,
                icon: Icons.verified_rounded,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _entryCard(_CarnetPlusLedgerEntry entry) {
    final isDeposit = entry.type == _CarnetPlusEntryType.deposit;
    final accent = isDeposit ? _carnetDeposit : _carnetWithdrawal;

    return _carnetPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: accent.withValues(alpha: 0.18)),
                ),
                child: Icon(
                  isDeposit
                      ? Icons.south_west_rounded
                      : Icons.north_east_rounded,
                  color: accent,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            entry.customerName,
                            style: const TextStyle(
                              color: _carnetInk,
                              fontWeight: FontWeight.w900,
                              fontSize: 15,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        _carnetStatusBadge(
                          entry.typeLabel,
                          tone: accent,
                          icon: isDeposit
                              ? Icons.arrow_downward_rounded
                              : Icons.arrow_upward_rounded,
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _carnetDateTime(entry.createdAt),
                      style: const TextStyle(
                        color: _carnetMuted,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    _carnetSignedMoney(entry.signedAmountHTG),
                    style: TextStyle(
                      color: accent,
                      fontWeight: FontWeight.w900,
                      fontSize: 18,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Solde ${_carnetMoney(entry.balanceAfterHTG)}',
                    style: const TextStyle(
                      color: _carnetMuted,
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _carnetDataTile(
                  'Compte',
                  entry.accountNumber,
                  labelColor: _carnetGold,
                  borderColor: _carnetGold.withValues(alpha: 0.20),
                  icon: Icons.credit_card_rounded,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _carnetDataTile(
                  'Vérification',
                  _carnetVerificationLabel(entry.verificationMethod),
                  borderColor: accent.withValues(alpha: 0.18),
                  icon: Icons.verified_user_rounded,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _carnetDataTile(
                  'Agent',
                  entry.agentName,
                  icon: Icons.badge_rounded,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _carnetDataTile(
                  'Reçu',
                  entry.receiptNumber,
                  borderColor: _carnetStrokeStrong,
                  icon: Icons.receipt_long_rounded,
                ),
              ),
            ],
          ),
          if (entry.verificationSummary.trim().isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              entry.verificationSummary,
              style: const TextStyle(
                color: _carnetMuted,
                fontWeight: FontWeight.w700,
                height: 1.4,
              ),
            ),
          ],
          if (entry.note.trim().isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Note: ${entry.note}',
              style: const TextStyle(
                color: _carnetMuted,
                fontWeight: FontWeight.w700,
                height: 1.4,
              ),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final recentAccounts = _snapshot.accounts.take(4).toList();
    final recentLedger = _snapshot.ledger.take(5).toList();
    final reconciliation = _todayReconciliation;

    return Theme(
      data: _carnetTheme(context),
      child: Scaffold(
        backgroundColor: _carnetBg,
        appBar: AppBar(
          title: const Text('Carnet+'),
          actions: [
            _serviceAiActionButton(
              context,
              serviceKey: 'carnetplus',
              resellerId: widget.resellerId,
            ),
            IconButton(
              tooltip: 'Actualiser',
              onPressed: _loadSnapshot,
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
        ),
        body: _carnetScreenBackground(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : RefreshIndicator(
                  backgroundColor: _carnetCard,
                  onRefresh: _loadSnapshot,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(14, 8, 14, 24),
                    children: [
                      _carnetPanel(
                        padding: const EdgeInsets.all(18),
                        gradient: LinearGradient(
                          colors: [
                            const Color(0xFFFFFBF6),
                            _carnetAccent.withValues(alpha: 0.08),
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                _carnetStatusBadge(
                                  'Poste caisse',
                                  tone: _carnetAccent,
                                  icon: Icons.shield_outlined,
                                ),
                                _carnetStatusBadge(
                                  'Registre synchronise',
                                  tone: _carnetDeposit,
                                  icon: Icons.verified_rounded,
                                ),
                              ],
                            ),
                            const SizedBox(height: 18),
                            const Text(
                              'Opérations Carnet+ au standard bancaire',
                              style: TextStyle(
                                color: _carnetInk,
                                fontWeight: FontWeight.w900,
                                fontSize: 26,
                                height: 1.15,
                              ),
                            ),
                            const SizedBox(height: 10),
                            const Text(
                              'Supervisez les soldes clients, comptabilisez chaque dépôt et retrait, et gardez une piste Carnet+ prête pour le rapprochement quotidien.',
                              style: TextStyle(
                                color: _carnetMuted,
                                fontWeight: FontWeight.w700,
                                height: 1.5,
                              ),
                            ),
                            const SizedBox(height: 20),
                            Text(
                              _carnetMoney(_totalHeldHTG),
                              style: const TextStyle(
                                color: _carnetAccent,
                                fontWeight: FontWeight.w900,
                                fontSize: 32,
                              ),
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'Encours client actuellement détenu en caisse',
                              style: TextStyle(
                                color: _carnetMuted,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 16),
                            Row(
                              children: [
                                Expanded(
                                  child: _carnetDataTile(
                                    'Commerce',
                                    _receiptBusinessName,
                                    borderColor: _carnetAccent.withValues(
                                      alpha: 0.18,
                                    ),
                                    icon: Icons.storefront_rounded,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: _carnetDataTile(
                                    'Agent',
                                    widget.agentName,
                                    borderColor: _carnetInfo.withValues(
                                      alpha: 0.18,
                                    ),
                                    icon: Icons.badge_rounded,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      _serviceAssistantSection(
                        context,
                        serviceKey: 'carnetplus',
                        resellerId: widget.resellerId,
                        accentColor: _carnetAccent,
                        backgroundColor: _carnetCard,
                        borderColor: _carnetStroke,
                        titleColor: _carnetInk,
                        bodyColor: _carnetMuted,
                      ),
                      const SizedBox(height: 18),
                      _carnetSectionHeading(
                        eyebrow: 'Aujourd’hui',
                        title: 'Résumé opérationnel',
                        subtitle:
                            'Volumes en direct et totaux de caisse pour le poste Carnet+ actuel.',
                      ),
                      const SizedBox(height: 12),
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final itemWidth = (constraints.maxWidth - 10) / 2;
                          return Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            children: [
                              SizedBox(
                                width: itemWidth,
                                child: _metricTile(
                                  label: 'Comptes actifs',
                                  value: '${_snapshot.accounts.length}',
                                  detail:
                                      'Portefeuille client rattaché à ce revendeur.',
                                  icon: Icons.groups_rounded,
                                  tone: _carnetInfo,
                                ),
                              ),
                              SizedBox(
                                width: itemWidth,
                                child: _metricTile(
                                  label: 'Dépôts du jour',
                                  value: _carnetMoney(
                                    _todayDepositsHTG,
                                    compact: true,
                                  ),
                                  detail:
                                      'Encaissements reçus et comptabilisés aujourd’hui.',
                                  icon: Icons.south_west_rounded,
                                  tone: _carnetDeposit,
                                ),
                              ),
                              SizedBox(
                                width: itemWidth,
                                child: _metricTile(
                                  label: 'Retraits du jour',
                                  value: _carnetMoney(
                                    _todayWithdrawalsHTG,
                                    compact: true,
                                  ),
                                  detail:
                                      'Décaissements validés après contrôle.',
                                  icon: Icons.north_east_rounded,
                                  tone: _carnetWithdrawal,
                                ),
                              ),
                              SizedBox(
                                width: itemWidth,
                                child: _metricTile(
                                  label: 'Mouvements comptabilisés',
                                  value: '${_snapshot.ledger.length}',
                                  detail:
                                      'Traçabilité complète sur tous les clients.',
                                  icon: Icons.receipt_long_rounded,
                                  tone: _carnetGold,
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 18),
                      _carnetSectionHeading(
                        eyebrow: 'Actions',
                        title: 'Enregistrer une opération client',
                        subtitle:
                            'Utilisez le même parcours contrôlé pour chaque encaissement, décaissement et revue du registre.',
                      ),
                      const SizedBox(height: 12),
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final itemWidth = constraints.maxWidth < 900
                              ? constraints.maxWidth
                              : (constraints.maxWidth - 20) / 3;
                          return Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            children: [
                              SizedBox(
                                width: itemWidth,
                                child: _actionTile(
                                  title: 'Enregistrer dépôt',
                                  subtitle:
                                      'Recevoir les espèces, créditer le compte et émettre un reçu propre.',
                                  icon: Icons.add_card_rounded,
                                  tag: 'Caisse +',
                                  tone: _carnetDeposit,
                                  onTap: _openDeposit,
                                ),
                              ),
                              SizedBox(
                                width: itemWidth,
                                child: _actionTile(
                                  title: 'Enregistrer retrait',
                                  subtitle:
                                      'Vérifier le client, débiter le solde et régler la sortie de caisse.',
                                  icon: Icons.outbox_rounded,
                                  tag: 'Caisse -',
                                  tone: _carnetWithdrawal,
                                  onTap: _openWithdrawal,
                                ),
                              ),
                              SizedBox(
                                width: itemWidth,
                                child: _actionTile(
                                  title: 'Ouvrir le registre',
                                  subtitle:
                                      'Consulter les comptes, rechercher les mouvements et réimprimer un reçu.',
                                  icon: Icons.menu_book_rounded,
                                  tag: 'Contrôle',
                                  tone: _carnetInfo,
                                  onTap: _openLedger,
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                      if (reconciliation != null) ...[
                        const SizedBox(height: 18),
                        _carnetSectionHeading(
                          eyebrow: 'Contrôle',
                          title: 'Rapprochement du jour',
                          subtitle:
                              'Confirmez ces chiffres avec la position de caisse avant la clôture.',
                        ),
                        const SizedBox(height: 12),
                        _carnetPanel(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    _carnetDate(reconciliation.day),
                                    style: const TextStyle(
                                      color: _carnetInk,
                                      fontWeight: FontWeight.w900,
                                      fontSize: 18,
                                    ),
                                  ),
                                  const Spacer(),
                                  _carnetStatusBadge(
                                    'Journal',
                                    tone: _carnetGold,
                                    icon: Icons.account_balance_rounded,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(
                                    child: _carnetDataTile(
                                      'Dépôts',
                                      _carnetMoney(reconciliation.depositsHTG),
                                      labelColor: _carnetDeposit,
                                      valueColor: _carnetDeposit,
                                      borderColor: _carnetDeposit.withValues(
                                        alpha: 0.20,
                                      ),
                                      icon: Icons.south_west_rounded,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: _carnetDataTile(
                                      'Retraits',
                                      _carnetMoney(
                                        reconciliation.withdrawalsHTG,
                                      ),
                                      labelColor: _carnetWithdrawal,
                                      valueColor: _carnetWithdrawal,
                                      borderColor: _carnetWithdrawal.withValues(
                                        alpha: 0.20,
                                      ),
                                      icon: Icons.north_east_rounded,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Expanded(
                                    child: _carnetDataTile(
                                      'Net caisse',
                                      _carnetMoney(reconciliation.netCashHTG),
                                      borderColor: _carnetInfo.withValues(
                                        alpha: 0.20,
                                      ),
                                      icon: Icons.calculate_rounded,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: _carnetDataTile(
                                      'Encours clôture',
                                      _carnetMoney(
                                        reconciliation.closingLiabilityHTG,
                                      ),
                                      labelColor: _carnetGold,
                                      valueColor: _carnetGold,
                                      borderColor: _carnetGold.withValues(
                                        alpha: 0.20,
                                      ),
                                      icon:
                                          Icons.account_balance_wallet_rounded,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 18),
                      _carnetSectionHeading(
                        eyebrow: 'Comptes',
                        title: 'Portefeuille clients',
                        subtitle: recentAccounts.isEmpty
                            ? 'Lancez un dépôt pour ouvrir le premier compte Carnet+ synchronisé.'
                            : 'Comptes récemment mis à jour avec solde, accès QR et coordonnées masquées.',
                      ),
                      const SizedBox(height: 12),
                      if (recentAccounts.isEmpty)
                        _carnetPanel(
                          child: const Text(
                            'Aucun compte Carnet+ pour ce commerce. Lancez un dépôt pour créer le premier compte synchronisé.',
                            style: TextStyle(
                              color: _carnetMuted,
                              fontWeight: FontWeight.w700,
                              height: 1.45,
                            ),
                          ),
                        )
                      else
                        ...recentAccounts.map(
                          (account) => Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: _accountCard(account),
                          ),
                        ),
                      const SizedBox(height: 18),
                      _carnetSectionHeading(
                        eyebrow: 'Mouvements',
                        title: 'Dernières transactions',
                        subtitle: recentLedger.isEmpty
                            ? 'Le registre est encore vide.'
                            : 'Écritures récentes avec contrôle et référence de reçu.',
                      ),
                      const SizedBox(height: 12),
                      if (recentLedger.isEmpty)
                        _carnetPanel(
                          child: const Text(
                            'Le registre Carnet+ est vide pour le moment.',
                            style: TextStyle(
                              color: _carnetMuted,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        )
                      else
                        ...recentLedger.map(
                          (entry) => Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: _entryCard(entry),
                          ),
                        ),
                    ],
                  ),
                ),
        ),
      ),
    );
  }
}

class _CarnetPlusDepositScreen extends StatefulWidget {
  final String resellerId;
  final String agentName;
  final String businessName;
  final List<_CarnetPlusAccount> accounts;

  const _CarnetPlusDepositScreen({
    required this.resellerId,
    required this.agentName,
    required this.businessName,
    required this.accounts,
  });

  @override
  State<_CarnetPlusDepositScreen> createState() =>
      _CarnetPlusDepositScreenState();
}

class _CarnetPlusDepositScreenState extends State<_CarnetPlusDepositScreen> {
  late final _CarnetPlusStore _store;
  late List<_CarnetPlusAccount> _accounts;
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _pinController = TextEditingController();
  final _amountController = TextEditingController();
  final _noteController = TextEditingController();

  _CarnetPlusAccount? _selectedAccount;
  bool _saving = false;
  bool _autoPrint = false;

  @override
  void initState() {
    super.initState();
    _store = _CarnetPlusStore(widget.resellerId, widget.agentName);
    _accounts = List<_CarnetPlusAccount>.from(widget.accounts)
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _pinController.dispose();
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _pickAccount() async {
    final picked = await _showCarnetAccountPicker(
      context,
      accounts: _accounts,
      title: 'Choisir un client à créditer',
    );
    if (picked == null || !mounted) return;
    setState(() => _selectedAccount = picked);
  }

  Future<void> _scanQr() async {
    final raw = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) => const _CarnetPlusScannerPage(
          title: 'Scanner QR Carnet+',
          hint:
              'Scannez le QR du compte client pour charger son profil Carnet+.',
        ),
      ),
    );
    if (!mounted || raw == null) return;
    final payload = _carnetParseQrPayload(raw);
    if (payload == null) {
      _showSnack('QR Carnet+ invalide.');
      return;
    }

    _CarnetPlusAccount? account;
    for (final candidate in _accounts) {
      if (payload.accountNumber.isNotEmpty &&
          candidate.accountNumber == payload.accountNumber) {
        account = candidate;
        break;
      }
      if (payload.phoneNumber.isNotEmpty &&
          candidate.phoneNumber == _carnetNormalizePhone(payload.phoneNumber)) {
        account = candidate;
        break;
      }
    }

    if (account == null) {
      _showSnack('Compte introuvable. Créez-le avec un dépôt.');
      return;
    }

    setState(() => _selectedAccount = account);
  }

  Future<void> _submit() async {
    if (_saving) return;
    if (!await requireSezaOsPaymentReady(context)) return;
    if (!mounted) return;

    final amount = double.tryParse(
      _amountController.text
          .replaceAll(RegExp(r'[^0-9.,]'), '')
          .replaceAll(',', '.')
          .trim(),
    );
    if (amount == null || amount <= 0) {
      _showSnack('Entrez un montant valide.');
      await FeedbackFX.fail();
      return;
    }

    setState(() => _saving = true);
    try {
      final customerName = _nameController.text.trim();
      final phoneNumber = _carnetNormalizePhone(_phoneController.text);
      final pin = _pinController.text.trim();

      if (_selectedAccount == null) {
        if (customerName.isEmpty) {
          _showSnack('Nom client requis.');
          await FeedbackFX.fail();
          return;
        }
        if (!_carnetPhoneLooksValid(phoneNumber)) {
          _showSnack('Téléphone invalide.');
          await FeedbackFX.fail();
          return;
        }
        if (pin.length < 4) {
          _showSnack('Créez un PIN client de 4 chiffres minimum.');
          await FeedbackFX.fail();
          return;
        }
      }

      final result = await _store.deposit(
        accountNumber: _selectedAccount?.accountNumber,
        customerName: _selectedAccount == null ? customerName : null,
        phoneNumber: _selectedAccount == null ? phoneNumber : null,
        customerPin: _selectedAccount == null ? pin : null,
        amount: amount,
        note: _noteController.text.trim(),
      );
      await FeedbackFX.success();

      if (_autoPrint && mounted) {
        await _printCarnetReceipt(
          context,
          entry: result.entry,
          businessName: widget.businessName,
        );
      }
      if (!mounted) return;
      Navigator.pop(context, result);
    } catch (error) {
      _showSnack(error.toString().replaceFirst('Exception: ', ''));
      await FeedbackFX.fail();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _selectedAccountBanner(_CarnetPlusAccount account) {
    return _carnetPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _carnetStatusBadge(
            'Compte existant',
            tone: _carnetDeposit,
            icon: Icons.account_balance_wallet_rounded,
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      account.customerName,
                      style: const TextStyle(
                        color: _carnetInk,
                        fontWeight: FontWeight.w900,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Compte sélectionné pour crédit.',
                      style: TextStyle(
                        color: _carnetMuted,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: () => setState(() => _selectedAccount = null),
                child: const Text('Nouveau client'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _carnetDataTile(
                  'Compte',
                  account.accountNumber,
                  labelColor: _carnetGold,
                  borderColor: _carnetGold.withValues(alpha: 0.20),
                  icon: Icons.credit_card_rounded,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _carnetDataTile(
                  'Téléphone',
                  account.phoneNumber,
                  icon: Icons.call_rounded,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Solde actuel: ${_carnetMoney(account.balanceHTG)}',
            style: const TextStyle(
              color: _carnetAccent,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final creatingNew = _selectedAccount == null;

    return Theme(
      data: _carnetTheme(context),
      child: Scaffold(
        backgroundColor: _carnetBg,
        appBar: AppBar(title: const Text('Dépôt Carnet+')),
        body: _carnetScreenBackground(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 24),
            children: [
              _carnetPanel(
                padding: const EdgeInsets.all(18),
                gradient: LinearGradient(
                  colors: [
                    const Color(0xFFFFFBF6),
                    _carnetDeposit.withValues(alpha: 0.08),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        _carnetStatusBadge(
                          'Encaissement',
                          tone: _carnetDeposit,
                          icon: Icons.south_west_rounded,
                        ),
                        const Spacer(),
                        _carnetStatusBadge(
                          'Reçu prêt',
                          tone: _carnetGold,
                          icon: Icons.receipt_long_rounded,
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Traitement du dépôt',
                      style: TextStyle(
                        color: _carnetInk,
                        fontWeight: FontWeight.w900,
                        fontSize: 24,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Recevez les espèces, identifiez le client et comptabilisez le dépôt dans le registre Carnet+ synchronisé.',
                      style: TextStyle(
                        color: _carnetMuted,
                        fontWeight: FontWeight.w700,
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              _carnetSectionHeading(
                eyebrow: 'Étape 1',
                title: 'Identifier le client',
                subtitle:
                    'Choisissez un compte existant ou ouvrez un nouveau compte Carnet+ pendant le même dépôt.',
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _accounts.isEmpty ? null : _pickAccount,
                      icon: const Icon(Icons.groups_rounded),
                      label: const Text('Choisir client'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _accounts.isEmpty ? null : _scanQr,
                      icon: const Icon(Icons.qr_code_scanner_rounded),
                      label: const Text('Scanner QR'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              if (_selectedAccount != null)
                _selectedAccountBanner(_selectedAccount!)
              else
                _carnetPanel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _carnetStatusBadge(
                        'Nouveau compte',
                        tone: _carnetInfo,
                        icon: Icons.person_add_alt_1_rounded,
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Nouveau compte client',
                        style: TextStyle(
                          color: _carnetInk,
                          fontWeight: FontWeight.w900,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _nameController,
                        textCapitalization: TextCapitalization.words,
                        style: const TextStyle(
                          color: _carnetInk,
                          fontWeight: FontWeight.w700,
                        ),
                        decoration: _carnetFieldDecoration('Nom client'),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _phoneController,
                        keyboardType: TextInputType.phone,
                        style: const TextStyle(
                          color: _carnetInk,
                          fontWeight: FontWeight.w700,
                        ),
                        decoration: _carnetFieldDecoration(
                          'Téléphone',
                          hintText: '509XXXXXXXX',
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _pinController,
                        keyboardType: TextInputType.number,
                        obscureText: true,
                        style: const TextStyle(
                          color: _carnetInk,
                          fontWeight: FontWeight.w700,
                        ),
                        decoration: _carnetFieldDecoration(
                          'PIN client',
                          hintText: '4 chiffres minimum',
                          helperText:
                              'Le numéro Carnet+ sera généré automatiquement au premier dépôt.',
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 18),
              _carnetSectionHeading(
                eyebrow: 'Étape 2',
                title: 'Enregistrer le dépôt',
                subtitle:
                    'Saisissez le montant reçu, ajoutez une note interne si nécessaire et choisissez si le reçu doit être imprimé immédiatement.',
              ),
              const SizedBox(height: 12),
              _carnetPanel(
                child: Column(
                  children: [
                    TextField(
                      controller: _amountController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      style: const TextStyle(
                        color: _carnetInk,
                        fontWeight: FontWeight.w700,
                      ),
                      decoration: _carnetFieldDecoration(
                        'Montant dépôt',
                        hintText: 'ex: 500',
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _noteController,
                      minLines: 2,
                      maxLines: 4,
                      style: const TextStyle(
                        color: _carnetInk,
                        fontWeight: FontWeight.w700,
                      ),
                      decoration: _carnetFieldDecoration(
                        'Note interne (optionnel)',
                        hintText:
                            'Encaissement comptoir, référence reçue, etc.',
                      ),
                    ),
                    const SizedBox(height: 10),
                    SwitchListTile.adaptive(
                      value: _autoPrint,
                      onChanged: (value) => setState(() => _autoPrint = value),
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'Imprimer le reçu après dépôt',
                        style: TextStyle(
                          color: _carnetInk,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      subtitle: const Text(
                        'Optionnel. Le reçu reste réimprimable depuis le registre.',
                        style: TextStyle(color: _carnetMuted),
                      ),
                      activeColor: _carnetAccent,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: _saving ? null : _submit,
                icon: _saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.add_card_rounded),
                label: Text(
                  creatingNew
                      ? 'Créer le compte et déposer'
                      : 'Créditer le compte',
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: _carnetDeposit,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  textStyle: const TextStyle(fontWeight: FontWeight.w900),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CarnetPlusWithdrawalScreen extends StatefulWidget {
  final String resellerId;
  final String agentName;
  final String businessName;
  final List<_CarnetPlusAccount> accounts;

  const _CarnetPlusWithdrawalScreen({
    required this.resellerId,
    required this.agentName,
    required this.businessName,
    required this.accounts,
  });

  @override
  State<_CarnetPlusWithdrawalScreen> createState() =>
      _CarnetPlusWithdrawalScreenState();
}

class _CarnetPlusWithdrawalScreenState
    extends State<_CarnetPlusWithdrawalScreen> {
  late final _CarnetPlusStore _store;
  late List<_CarnetPlusAccount> _accounts;
  final _amountController = TextEditingController();
  final _noteController = TextEditingController();
  final _pinController = TextEditingController();
  final _otpController = TextEditingController();

  _CarnetPlusAccount? _selectedAccount;
  _CarnetPlusVerificationMethod _verificationMethod =
      _CarnetPlusVerificationMethod.pin;
  String? _generatedOtp;
  DateTime? _otpExpiry;
  bool _qrVerified = false;
  bool _saving = false;
  bool _autoPrint = false;

  @override
  void initState() {
    super.initState();
    _store = _CarnetPlusStore(widget.resellerId, widget.agentName);
    _accounts = List<_CarnetPlusAccount>.from(widget.accounts)
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
  }

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    _pinController.dispose();
    _otpController.dispose();
    super.dispose();
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  void _resetVerificationState() {
    _pinController.clear();
    _otpController.clear();
    _generatedOtp = null;
    _otpExpiry = null;
    _qrVerified = false;
  }

  Future<void> _pickAccount() async {
    final picked = await _showCarnetAccountPicker(
      context,
      accounts: _accounts,
      title: 'Choisir un client à débiter',
    );
    if (picked == null || !mounted) return;
    setState(() {
      _selectedAccount = picked;
      _resetVerificationState();
    });
  }

  Future<void> _scanQr({bool verifyOnly = false}) async {
    final raw = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) => const _CarnetPlusScannerPage(
          title: 'Scanner QR Carnet+',
          hint:
              'Scannez le QR du carnet client pour sélectionner ou vérifier le compte.',
        ),
      ),
    );
    if (!mounted || raw == null) return;
    final payload = _carnetParseQrPayload(raw);
    if (payload == null) {
      _showSnack('QR Carnet+ invalide.');
      return;
    }

    _CarnetPlusAccount? matched;
    for (final account in _accounts) {
      if (payload.accountNumber.isNotEmpty &&
          account.accountNumber == payload.accountNumber) {
        matched = account;
        break;
      }
      if (payload.phoneNumber.isNotEmpty &&
          account.phoneNumber == _carnetNormalizePhone(payload.phoneNumber)) {
        matched = account;
        break;
      }
    }

    if (matched == null) {
      _showSnack('Compte introuvable pour ce QR.');
      return;
    }

    if (_selectedAccount == null || !verifyOnly) {
      setState(() {
        _selectedAccount = matched;
        _qrVerified = _verificationMethod == _CarnetPlusVerificationMethod.qr;
      });
      return;
    }

    if (_selectedAccount!.accountNumber != matched.accountNumber) {
      _showSnack('Le QR scanné ne correspond pas au compte sélectionné.');
      await FeedbackFX.fail();
      return;
    }

    setState(() => _qrVerified = true);
    _showSnack('QR validé pour le retrait.');
  }

  Future<void> _generateOtp() async {
    if (_selectedAccount == null) {
      _showSnack('Sélectionnez un client avant de générer un OTP.');
      return;
    }

    final code = (DateTime.now().microsecondsSinceEpoch % 1000000)
        .toString()
        .padLeft(6, '0');
    final expiry = DateTime.now().add(const Duration(minutes: 5));
    setState(() {
      _generatedOtp = code;
      _otpExpiry = expiry;
    });

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: _carnetCard,
          title: const Text('OTP client', style: TextStyle(color: _carnetInk)),
          content: Text(
            'Code: $code\nValide jusqu’à ${_carnetDateTime(expiry)}\n\nL’agent peut demander ce code au client avant de remettre les espèces.',
            style: const TextStyle(color: _carnetMuted, height: 1.45),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Fermer'),
            ),
          ],
        );
      },
    );
  }

  String? _validationErrorForVerification() {
    switch (_verificationMethod) {
      case _CarnetPlusVerificationMethod.pin:
        final typed = _pinController.text.trim();
        if (typed.length < 4) return 'PIN client requis.';
        return null;
      case _CarnetPlusVerificationMethod.otp:
        final code = _otpController.text.trim();
        if ((_generatedOtp ?? '').isEmpty || _otpExpiry == null) {
          return 'Générez un OTP avant le retrait.';
        }
        if (DateTime.now().isAfter(_otpExpiry!)) {
          return 'OTP expiré. Générez un nouveau code.';
        }
        if (code != _generatedOtp) return 'OTP invalide.';
        return null;
      case _CarnetPlusVerificationMethod.qr:
        return _qrVerified ? null : 'Scannez le QR du client pour valider.';
    }
  }

  Future<void> _submit() async {
    if (_saving) return;
    if (!await requireSezaOsPaymentReady(context)) return;
    if (!mounted) return;
    final account = _selectedAccount;
    if (account == null) {
      _showSnack('Sélectionnez un compte client.');
      await FeedbackFX.fail();
      return;
    }

    final amount = double.tryParse(
      _amountController.text
          .replaceAll(RegExp(r'[^0-9.,]'), '')
          .replaceAll(',', '.')
          .trim(),
    );
    if (amount == null || amount <= 0) {
      _showSnack('Entrez un montant valide.');
      await FeedbackFX.fail();
      return;
    }

    final verificationError = _validationErrorForVerification();
    if (verificationError != null) {
      _showSnack(verificationError);
      await FeedbackFX.fail();
      return;
    }

    setState(() => _saving = true);
    try {
      if (amount > account.balanceHTG) {
        _showSnack('Le retrait dépasse le solde disponible.');
        await FeedbackFX.fail();
        return;
      }

      String verificationValue;
      switch (_verificationMethod) {
        case _CarnetPlusVerificationMethod.pin:
          verificationValue = _pinController.text.trim();
          break;
        case _CarnetPlusVerificationMethod.otp:
          verificationValue = _otpController.text.trim();
          break;
        case _CarnetPlusVerificationMethod.qr:
          verificationValue = 'QR client scanné et confirmé';
          break;
      }

      final result = await _store.withdraw(
        accountNumber: account.accountNumber,
        amount: amount,
        verificationMethod: _verificationMethod,
        verificationValue: verificationValue,
        note: _noteController.text.trim(),
      );
      await FeedbackFX.success();

      if (_autoPrint && mounted) {
        await _printCarnetReceipt(
          context,
          entry: result.entry,
          businessName: widget.businessName,
        );
      }
      if (!mounted) return;
      Navigator.pop(context, result);
    } catch (error) {
      _showSnack(error.toString().replaceFirst('Exception: ', ''));
      await FeedbackFX.fail();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _verificationChip(
    _CarnetPlusVerificationMethod method,
    String label,
    IconData icon,
  ) {
    final selected = _verificationMethod == method;
    return ChoiceChip(
      selected: selected,
      onSelected: (_) {
        setState(() {
          _verificationMethod = method;
          _resetVerificationState();
        });
      },
      avatar: Icon(
        icon,
        color: selected ? _carnetAccent : _carnetMuted,
        size: 18,
      ),
      label: Text(label),
      labelStyle: TextStyle(
        color: selected ? _carnetAccent : _carnetInk,
        fontWeight: FontWeight.w900,
      ),
      backgroundColor: _carnetCard,
      selectedColor: _carnetAccent.withValues(alpha: 0.12),
      side: BorderSide(
        color: selected ? _carnetAccent.withValues(alpha: 0.30) : _carnetStroke,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final account = _selectedAccount;

    return Theme(
      data: _carnetTheme(context),
      child: Scaffold(
        backgroundColor: _carnetBg,
        appBar: AppBar(title: const Text('Retrait Carnet+')),
        body: _carnetScreenBackground(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 24),
            children: [
              _carnetPanel(
                padding: const EdgeInsets.all(18),
                gradient: LinearGradient(
                  colors: [
                    const Color(0xFFFFFBF6),
                    _carnetWithdrawal.withValues(alpha: 0.08),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        _carnetStatusBadge(
                          'Décaissement',
                          tone: _carnetWithdrawal,
                          icon: Icons.north_east_rounded,
                        ),
                        const Spacer(),
                        _carnetStatusBadge(
                          'Contrôle requis',
                          tone: _carnetGold,
                          icon: Icons.verified_user_rounded,
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Traitement du retrait',
                      style: TextStyle(
                        color: _carnetInk,
                        fontWeight: FontWeight.w900,
                        fontSize: 24,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Sélectionnez le client, confirmez son identité par PIN, OTP ou QR, puis décaissez le montant dans la limite du solde disponible.',
                      style: TextStyle(
                        color: _carnetMuted,
                        fontWeight: FontWeight.w700,
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              _carnetSectionHeading(
                eyebrow: 'Étape 1',
                title: 'Sélectionner le compte client',
                subtitle:
                    'Choisissez directement le compte ou scannez le QR Carnet+ avant d’enregistrer le retrait.',
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _accounts.isEmpty ? null : _pickAccount,
                      icon: const Icon(Icons.groups_rounded),
                      label: const Text('Choisir client'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _accounts.isEmpty ? null : () => _scanQr(),
                      icon: const Icon(Icons.qr_code_scanner_rounded),
                      label: const Text('Scanner QR'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              if (account == null)
                _carnetPanel(
                  child: const Text(
                    'Aucun client sélectionné. Choisissez un compte Carnet+ existant avant de débiter.',
                    style: TextStyle(
                      color: _carnetMuted,
                      fontWeight: FontWeight.w700,
                      height: 1.45,
                    ),
                  ),
                )
              else
                _carnetPanel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _carnetStatusBadge(
                                  'Compte sélectionné',
                                  tone: _carnetInfo,
                                  icon: Icons.account_balance_wallet_rounded,
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  account.customerName,
                                  style: const TextStyle(
                                    color: _carnetInk,
                                    fontWeight: FontWeight.w900,
                                    fontSize: 16,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          TextButton(
                            onPressed: () => setState(() {
                              _selectedAccount = null;
                              _resetVerificationState();
                            }),
                            child: const Text('Changer'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: _carnetDataTile(
                              'Compte',
                              account.accountNumber,
                              labelColor: _carnetGold,
                              borderColor: _carnetGold.withValues(alpha: 0.20),
                              icon: Icons.credit_card_rounded,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _carnetDataTile(
                              'Téléphone',
                              account.phoneNumber,
                              icon: Icons.call_rounded,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Solde disponible: ${_carnetMoney(account.balanceHTG)}',
                        style: const TextStyle(
                          color: _carnetGold,
                          fontWeight: FontWeight.w900,
                          fontSize: 16,
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 18),
              _carnetSectionHeading(
                eyebrow: 'Étape 2',
                title: 'Vérifier et autoriser',
                subtitle:
                    'Le système refusera tout retrait supérieur au solde disponible.',
              ),
              const SizedBox(height: 12),
              _carnetPanel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      controller: _amountController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      style: const TextStyle(
                        color: _carnetInk,
                        fontWeight: FontWeight.w700,
                      ),
                      decoration: _carnetFieldDecoration(
                        'Montant retrait',
                        hintText: 'ex: 150',
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'Vérification client',
                      style: TextStyle(
                        color: _carnetInk,
                        fontWeight: FontWeight.w900,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        _verificationChip(
                          _CarnetPlusVerificationMethod.pin,
                          'PIN',
                          Icons.pin_rounded,
                        ),
                        _verificationChip(
                          _CarnetPlusVerificationMethod.otp,
                          'OTP',
                          Icons.password_rounded,
                        ),
                        _verificationChip(
                          _CarnetPlusVerificationMethod.qr,
                          'QR',
                          Icons.qr_code_rounded,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (_verificationMethod ==
                        _CarnetPlusVerificationMethod.pin)
                      TextField(
                        controller: _pinController,
                        obscureText: true,
                        keyboardType: TextInputType.number,
                        style: const TextStyle(
                          color: _carnetInk,
                          fontWeight: FontWeight.w700,
                        ),
                        decoration: _carnetFieldDecoration(
                          'PIN client',
                          hintText: 'Entrez le PIN du client',
                        ),
                      ),
                    if (_verificationMethod ==
                        _CarnetPlusVerificationMethod.otp) ...[
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _otpController,
                              keyboardType: TextInputType.number,
                              style: const TextStyle(
                                color: _carnetInk,
                                fontWeight: FontWeight.w700,
                              ),
                              decoration: _carnetFieldDecoration(
                                'OTP client',
                                hintText: 'Entrez le code reçu',
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          FilledButton(
                            onPressed: _generateOtp,
                            style: FilledButton.styleFrom(
                              backgroundColor: _carnetGold,
                              foregroundColor: Colors.white,
                            ),
                            child: const Text('Générer'),
                          ),
                        ],
                      ),
                      if ((_generatedOtp ?? '').isNotEmpty &&
                          _otpExpiry != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          'OTP actif jusqu’à ${_carnetDateTime(_otpExpiry!)}',
                          style: const TextStyle(
                            color: _carnetMuted,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ],
                    if (_verificationMethod ==
                        _CarnetPlusVerificationMethod.qr) ...[
                      FilledButton.icon(
                        onPressed: account == null
                            ? null
                            : () => _scanQr(verifyOnly: true),
                        style: FilledButton.styleFrom(
                          backgroundColor: _carnetAccent,
                          foregroundColor: Colors.white,
                        ),
                        icon: Icon(
                          _qrVerified
                              ? Icons.verified_rounded
                              : Icons.qr_code_scanner_rounded,
                        ),
                        label: Text(
                          _qrVerified ? 'QR validé' : 'Scanner pour vérifier',
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 18),
              _carnetSectionHeading(
                eyebrow: 'Étape 3',
                title: 'Finaliser le paiement',
                subtitle:
                    'Ajoutez une note de règlement si besoin et imprimez le reçu de retrait pour le client ou l’archive caisse.',
              ),
              const SizedBox(height: 12),
              _carnetPanel(
                child: Column(
                  children: [
                    TextField(
                      controller: _noteController,
                      minLines: 2,
                      maxLines: 4,
                      style: const TextStyle(
                        color: _carnetInk,
                        fontWeight: FontWeight.w700,
                      ),
                      decoration: _carnetFieldDecoration(
                        'Note interne (optionnel)',
                        hintText: 'Référence paiement, observation agent, etc.',
                      ),
                    ),
                    const SizedBox(height: 10),
                    SwitchListTile.adaptive(
                      value: _autoPrint,
                      onChanged: (value) => setState(() => _autoPrint = value),
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'Imprimer le reçu après retrait',
                        style: TextStyle(
                          color: _carnetInk,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      subtitle: const Text(
                        'Utile pour faire signer ou remettre une preuve client.',
                        style: TextStyle(color: _carnetMuted),
                      ),
                      activeColor: _carnetAccent,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: _saving ? null : _submit,
                icon: _saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.outbox_rounded),
                label: const Text('Débiter et décaisser'),
                style: FilledButton.styleFrom(
                  backgroundColor: _carnetWithdrawal,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  textStyle: const TextStyle(fontWeight: FontWeight.w900),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CarnetPlusLedgerScreen extends StatefulWidget {
  final String resellerId;
  final String agentName;
  final String businessName;

  const _CarnetPlusLedgerScreen({
    required this.resellerId,
    required this.agentName,
    required this.businessName,
  });

  @override
  State<_CarnetPlusLedgerScreen> createState() =>
      _CarnetPlusLedgerScreenState();
}

class _CarnetPlusLedgerScreenState extends State<_CarnetPlusLedgerScreen> {
  late final _CarnetPlusStore _store;
  _CarnetPlusSnapshot _snapshot = _CarnetPlusSnapshot.empty();
  bool _loading = true;
  String _query = '';
  String? _selectedAccountNumber;
  _CarnetPlusLedgerFilter _filter = _CarnetPlusLedgerFilter.all;

  @override
  void initState() {
    super.initState();
    _store = _CarnetPlusStore(widget.resellerId, widget.agentName);
    unawaited(_loadSnapshot());
  }

  Future<void> _loadSnapshot() async {
    final snapshot = await _store.load();
    if (!mounted) return;
    setState(() {
      _snapshot = snapshot;
      _loading = false;
    });
  }

  List<_CarnetPlusAccount> get _filteredAccounts {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return _snapshot.accounts;
    return _snapshot.accounts.where((account) {
      return account.lookupBlob.contains(q);
    }).toList();
  }

  List<_CarnetPlusLedgerEntry> get _filteredLedger {
    final q = _query.trim().toLowerCase();
    return _snapshot.ledger.where((entry) {
      if (_selectedAccountNumber != null &&
          entry.accountNumber != _selectedAccountNumber) {
        return false;
      }
      if (_filter == _CarnetPlusLedgerFilter.deposit &&
          entry.type != _CarnetPlusEntryType.deposit) {
        return false;
      }
      if (_filter == _CarnetPlusLedgerFilter.withdrawal &&
          entry.type != _CarnetPlusEntryType.withdrawal) {
        return false;
      }
      if (q.isEmpty) return true;
      final haystack =
          '${entry.customerName} ${entry.accountNumber} ${entry.phoneNumber} ${entry.agentName} ${entry.typeLabel}'
              .toLowerCase();
      return haystack.contains(q);
    }).toList();
  }

  Widget _ledgerFilterChip(_CarnetPlusLedgerFilter filter, String label) {
    final selected = _filter == filter;
    return ChoiceChip(
      selected: selected,
      onSelected: (_) => setState(() => _filter = filter),
      label: Text(label),
      labelStyle: TextStyle(
        color: selected ? _carnetAccent : _carnetInk,
        fontWeight: FontWeight.w900,
      ),
      backgroundColor: _carnetCard,
      selectedColor: _carnetAccent.withValues(alpha: 0.12),
      side: BorderSide(
        color: selected ? _carnetAccent.withValues(alpha: 0.30) : _carnetStroke,
      ),
    );
  }

  Widget _accountCard(_CarnetPlusAccount account) {
    final selected = _selectedAccountNumber == account.accountNumber;
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: () {
        setState(() {
          _selectedAccountNumber = selected ? null : account.accountNumber;
        });
      },
      child: _carnetPanel(
        color: selected ? _carnetAccent.withValues(alpha: 0.08) : _carnetCard,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _carnetStatusBadge(
                        selected ? 'Filtre actif' : 'Compte client',
                        tone: selected ? _carnetAccent : _carnetInfo,
                        icon: selected
                            ? Icons.filter_alt_rounded
                            : Icons.account_balance_wallet_rounded,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        account.customerName,
                        style: const TextStyle(
                          color: _carnetInk,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                ),
                if (selected)
                  const Icon(Icons.check_circle_rounded, color: _carnetAccent),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _carnetDataTile(
                    'Compte',
                    account.accountNumber,
                    labelColor: _carnetGold,
                    borderColor: _carnetGold.withValues(alpha: 0.20),
                    icon: Icons.credit_card_rounded,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _carnetDataTile(
                    'Téléphone',
                    account.phoneNumber,
                    icon: Icons.call_rounded,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'Solde actuel: ${_carnetMoney(account.balanceHTG)}',
              style: TextStyle(
                color: selected ? _carnetAccent : _carnetInk,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                TextButton.icon(
                  onPressed: () => _showCarnetQrSheet(context, account),
                  icon: const Icon(Icons.qr_code_2_rounded),
                  label: const Text('QR'),
                ),
                const Spacer(),
                Text(
                  selected ? 'Filtre actif' : 'Touchez pour filtrer',
                  style: const TextStyle(
                    color: _carnetMuted,
                    fontWeight: FontWeight.w700,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _ledgerEntryCard(_CarnetPlusLedgerEntry entry) {
    final isDeposit = entry.type == _CarnetPlusEntryType.deposit;
    final accent = isDeposit ? _carnetDeposit : _carnetWithdrawal;
    Widget infoTile(
      String label,
      String value, {
      Color labelColor = _carnetMuted,
      Color valueColor = _carnetInk,
      Color borderColor = _carnetStroke,
    }) {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: _carnetCardAlt,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: borderColor),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label.toUpperCase(),
              style: TextStyle(
                color: labelColor,
                fontWeight: FontWeight.w800,
                fontSize: 11,
                letterSpacing: 0.3,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              value.trim().isEmpty ? '—' : value.trim(),
              style: TextStyle(
                color: valueColor,
                fontWeight: FontWeight.w900,
                fontSize: 13,
              ),
            ),
          ],
        ),
      );
    }

    return _carnetPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  isDeposit
                      ? Icons.south_west_rounded
                      : Icons.north_east_rounded,
                  color: accent,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.customerName,
                      style: const TextStyle(
                        color: _carnetInk,
                        fontWeight: FontWeight.w900,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${entry.typeLabel} • ${_carnetDateTime(entry.createdAt)}',
                      style: const TextStyle(
                        color: _carnetMuted,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    _carnetSignedMoney(entry.signedAmountHTG),
                    style: TextStyle(
                      color: accent,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _carnetMoney(entry.balanceAfterHTG),
                    style: const TextStyle(
                      color: _carnetInk,
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          infoTile(
            'Commerce',
            widget.businessName,
            labelColor: _carnetAccent,
            borderColor: _carnetAccent.withValues(alpha: 0.20),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: infoTile(
                  'No compte',
                  entry.accountNumber,
                  labelColor: _carnetGold,
                  borderColor: _carnetGold.withValues(alpha: 0.20),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: infoTile(
                  "Nom de l'agent",
                  entry.agentName,
                  borderColor: _carnetStrokeStrong,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: infoTile(
                  'Téléphone',
                  entry.phoneNumber,
                  borderColor: _carnetStrokeStrong,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: infoTile(
                  'Vérification',
                  _carnetVerificationLabel(entry.verificationMethod),
                  borderColor: accent.withValues(alpha: 0.20),
                ),
              ),
            ],
          ),
          if (entry.verificationSummary.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              entry.verificationSummary,
              style: TextStyle(
                color: _carnetMuted.withValues(alpha: 0.95),
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
            ),
          ],
          if (entry.note.trim().isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              'Note : ${entry.note}',
              style: TextStyle(
                color: _carnetMuted.withValues(alpha: 0.95),
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              Text(
                'Reçu : ${entry.receiptNumber}',
                style: const TextStyle(
                  color: _carnetMuted,
                  fontWeight: FontWeight.w700,
                  fontSize: 11,
                ),
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: () => _printCarnetReceipt(
                  context,
                  entry: entry,
                  businessName: widget.businessName,
                ),
                icon: const Icon(Icons.print_rounded),
                label: const Text('Reçu'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final accounts = _filteredAccounts;
    final ledger = _filteredLedger;
    final reconciliation = _carnetReconciliationRows(_snapshot.ledger).take(7);

    return Theme(
      data: _carnetTheme(context),
      child: Scaffold(
        backgroundColor: _carnetBg,
        appBar: AppBar(
          title: const Text('Registre Carnet+'),
          actions: [
            IconButton(
              tooltip: 'Actualiser',
              onPressed: _loadSnapshot,
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
        ),
        body: _carnetScreenBackground(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : RefreshIndicator(
                  backgroundColor: _carnetCard,
                  onRefresh: _loadSnapshot,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(14, 8, 14, 24),
                    children: [
                      _carnetPanel(
                        padding: const EdgeInsets.all(18),
                        gradient: LinearGradient(
                          colors: [
                            const Color(0xFFFFFBF6),
                            _carnetInfo.withValues(alpha: 0.08),
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                _carnetStatusBadge(
                                  'Vue contrôle',
                                  tone: _carnetInfo,
                                  icon: Icons.menu_book_rounded,
                                ),
                                const Spacer(),
                                _carnetStatusBadge(
                                  '${_snapshot.ledger.length} mouvements',
                                  tone: _carnetGold,
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            const Text(
                              'Registre client et contrôles journaliers',
                              style: TextStyle(
                                color: _carnetInk,
                                fontWeight: FontWeight.w900,
                                fontSize: 24,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              '${_snapshot.accounts.length} comptes synchronisés • agent ${widget.agentName}',
                              style: const TextStyle(
                                color: _carnetMuted,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                      _carnetSectionHeading(
                        eyebrow: 'Recherche',
                        title: 'Trouver un compte ou un mouvement',
                        subtitle:
                            'Filtrez par texte, type de mouvement ou compte client sélectionné.',
                      ),
                      const SizedBox(height: 12),
                      _carnetPanel(
                        child: Column(
                          children: [
                            TextField(
                              onChanged: (value) =>
                                  setState(() => _query = value),
                              style: const TextStyle(
                                color: _carnetInk,
                                fontWeight: FontWeight.w700,
                              ),
                              decoration: _carnetFieldDecoration(
                                'Recherche',
                                hintText: 'Client, compte, téléphone, agent',
                                suffixIcon: const Icon(
                                  Icons.search_rounded,
                                  color: _carnetAccent,
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            Wrap(
                              spacing: 10,
                              runSpacing: 10,
                              children: [
                                _ledgerFilterChip(
                                  _CarnetPlusLedgerFilter.all,
                                  'Tout',
                                ),
                                _ledgerFilterChip(
                                  _CarnetPlusLedgerFilter.deposit,
                                  'Dépôts',
                                ),
                                _ledgerFilterChip(
                                  _CarnetPlusLedgerFilter.withdrawal,
                                  'Retraits',
                                ),
                                if (_selectedAccountNumber != null)
                                  ActionChip(
                                    onPressed: () => setState(
                                      () => _selectedAccountNumber = null,
                                    ),
                                    label: const Text('Retirer filtre compte'),
                                    avatar: const Icon(
                                      Icons.close_rounded,
                                      size: 18,
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                      _carnetSectionHeading(
                        eyebrow: 'Contrôle',
                        title: 'Rapprochement quotidien',
                        subtitle:
                            'Totaux journaliers pour le contrôle du journal et l’équilibrage caisse.',
                      ),
                      const SizedBox(height: 12),
                      if (_snapshot.ledger.isEmpty)
                        _carnetPanel(
                          child: const Text(
                            'Aucun rapprochement disponible tant que le registre est vide.',
                            style: TextStyle(
                              color: _carnetMuted,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        )
                      else
                        ...reconciliation.map(
                          (row) => Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: _carnetPanel(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Text(
                                        _carnetDate(row.day),
                                        style: const TextStyle(
                                          color: _carnetInk,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                      const Spacer(),
                                      _carnetStatusBadge(
                                        '${row.transactionCount} mouvements',
                                        tone: _carnetInfo,
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: _carnetDataTile(
                                          'Dépôts',
                                          _carnetMoney(row.depositsHTG),
                                          labelColor: _carnetDeposit,
                                          valueColor: _carnetDeposit,
                                          borderColor: _carnetDeposit
                                              .withValues(alpha: 0.20),
                                          icon: Icons.south_west_rounded,
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: _carnetDataTile(
                                          'Retraits',
                                          _carnetMoney(row.withdrawalsHTG),
                                          labelColor: _carnetWithdrawal,
                                          valueColor: _carnetWithdrawal,
                                          borderColor: _carnetWithdrawal
                                              .withValues(alpha: 0.20),
                                          icon: Icons.north_east_rounded,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: _carnetDataTile(
                                          'Net caisse',
                                          _carnetMoney(row.netCashHTG),
                                          borderColor: _carnetInfo.withValues(
                                            alpha: 0.20,
                                          ),
                                          icon: Icons.calculate_rounded,
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: _carnetDataTile(
                                          'Encours fin journée',
                                          _carnetMoney(row.closingLiabilityHTG),
                                          labelColor: _carnetGold,
                                          valueColor: _carnetGold,
                                          borderColor: _carnetGold.withValues(
                                            alpha: 0.20,
                                          ),
                                          icon: Icons.account_balance_rounded,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      const SizedBox(height: 18),
                      _carnetSectionHeading(
                        eyebrow: 'Comptes',
                        title: 'Comptes clients',
                        subtitle: accounts.isEmpty
                            ? 'Aucun compte ne correspond aux filtres.'
                            : 'Touchez un compte pour filtrer le registre sur ce client.',
                      ),
                      const SizedBox(height: 12),
                      if (accounts.isEmpty)
                        _carnetPanel(
                          child: const Text(
                            'Aucun compte ne correspond aux filtres.',
                            style: TextStyle(
                              color: _carnetMuted,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        )
                      else
                        ...accounts.map(
                          (account) => Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: _accountCard(account),
                          ),
                        ),
                      const SizedBox(height: 18),
                      _carnetSectionHeading(
                        eyebrow: 'Mouvements',
                        title: 'Historique des transactions',
                        subtitle: ledger.isEmpty
                            ? 'Aucune transaction pour les filtres sélectionnés.'
                            : 'Les écritures restent imprimables avec le nouveau reçu HT.',
                      ),
                      const SizedBox(height: 12),
                      if (ledger.isEmpty)
                        _carnetPanel(
                          child: const Text(
                            'Aucune transaction pour les filtres sélectionnés.',
                            style: TextStyle(
                              color: _carnetMuted,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        )
                      else
                        ...ledger.map(
                          (entry) => Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: _ledgerEntryCard(entry),
                          ),
                        ),
                    ],
                  ),
                ),
        ),
      ),
    );
  }
}
