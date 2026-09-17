import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

enum ExternalWalletApp { moncash, natcash }

class WalletNotificationEvent {
  final ExternalWalletApp wallet;
  final String title;
  final String text;
  final String raw;
  final DateTime detectedAt;

  const WalletNotificationEvent({
    required this.wallet,
    required this.title,
    required this.text,
    required this.raw,
    required this.detectedAt,
  });

  factory WalletNotificationEvent.fromMap(Map<dynamic, dynamic> raw) {
    final walletText = (raw['wallet'] ?? '').toString().toLowerCase();
    return WalletNotificationEvent(
      wallet: walletText.contains('nat')
          ? ExternalWalletApp.natcash
          : ExternalWalletApp.moncash,
      title: (raw['title'] ?? '').toString(),
      text: [
        (raw['text'] ?? '').toString(),
        (raw['bigText'] ?? '').toString(),
      ].where((v) => v.trim().isNotEmpty).join(' '),
      raw: (raw['raw'] ?? '').toString(),
      detectedAt: DateTime.now(),
    );
  }
}

class ExternalWalletAppLauncher {
  static const MethodChannel _channel = MethodChannel(
    'com.sezapay.pos/external_wallet_apps',
  );
  static const EventChannel _events = EventChannel(
    'com.sezapay.pos/wallet_monitor_events',
  );

  static Stream<WalletNotificationEvent>? _stream;

  static Stream<WalletNotificationEvent> get notificationEvents {
    // Notification monitoring is an Android POS capability. Returning an
    // empty stream elsewhere prevents iOS/web from trying to activate the
    // Android EventChannel and surfacing a MissingPluginException widget
    // error during dashboard startup.
    if (defaultTargetPlatform != TargetPlatform.android) {
      return const Stream<WalletNotificationEvent>.empty();
    }
    _stream ??= _events.receiveBroadcastStream().map((event) {
      if (event is Map) return WalletNotificationEvent.fromMap(event);
      return WalletNotificationEvent.fromMap(const <String, dynamic>{});
    });
    return _stream!;
  }

  static String walletKey(ExternalWalletApp wallet) {
    switch (wallet) {
      case ExternalWalletApp.moncash:
        return 'moncash';
      case ExternalWalletApp.natcash:
        return 'natcash';
    }
  }

  static String walletLabel(ExternalWalletApp wallet) {
    switch (wallet) {
      case ExternalWalletApp.moncash:
        return 'MonCash';
      case ExternalWalletApp.natcash:
        return 'Natcash';
    }
  }

  static Future<bool> isInstalled(ExternalWalletApp wallet) async {
    if (defaultTargetPlatform != TargetPlatform.android) return false;
    final ok = await _channel.invokeMethod<bool>('isWalletInstalled', {
      'wallet': walletKey(wallet),
    });
    return ok ?? false;
  }

  static Future<bool> hasNotificationMonitorPermission() async {
    if (defaultTargetPlatform != TargetPlatform.android) return false;
    final ok = await _channel.invokeMethod<bool>(
      'hasNotificationListenerPermission',
    );
    return ok ?? false;
  }

  static Future<void> requestNotificationMonitorPermission() async {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    await _channel.invokeMethod<void>('requestNotificationListenerPermission');
  }

  static Future<List<WalletNotificationEvent>> pendingNotifications() async {
    if (defaultTargetPlatform != TargetPlatform.android) {
      return const <WalletNotificationEvent>[];
    }
    final raw = await _channel.invokeMethod<List<dynamic>>(
      'getPendingWalletNotifications',
    );
    return (raw ?? const <dynamic>[])
        .whereType<Map<dynamic, dynamic>>()
        .map(WalletNotificationEvent.fromMap)
        .toList();
  }

  static Future<void> clearPendingNotifications() async {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    await _channel.invokeMethod<void>('clearPendingWalletNotifications');
  }

  static Future<bool> launch(ExternalWalletApp wallet) async {
    if (defaultTargetPlatform != TargetPlatform.android) return false;
    final ok = await _channel.invokeMethod<bool>('launchWallet', {
      'wallet': walletKey(wallet),
    });
    return ok ?? false;
  }
}
