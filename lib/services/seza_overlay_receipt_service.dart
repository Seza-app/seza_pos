import 'dart:async';

import 'package:flutter/services.dart';

class SezaOverlayReceiptEvent {
  final String paymentMethod;
  final String amountHTG;
  final String phone;
  final String referenceId;
  final String feeHTG;
  final String totalHTG;
  final String action;

  const SezaOverlayReceiptEvent({
    required this.paymentMethod,
    required this.amountHTG,
    required this.phone,
    required this.referenceId,
    required this.feeHTG,
    required this.totalHTG,
    required this.action,
  });

  factory SezaOverlayReceiptEvent.fromMap(Map<dynamic, dynamic> raw) {
    String pick(String key) => (raw[key] ?? '').toString().trim();
    return SezaOverlayReceiptEvent(
      paymentMethod: pick('paymentMethod').toLowerCase(),
      amountHTG: pick('amountHTG'),
      phone: pick('phone'),
      referenceId: pick('referenceId'),
      feeHTG: pick('feeHTG'),
      totalHTG: pick('totalHTG'),
      action: pick('action').toLowerCase(),
    );
  }
}

class SezaOverlayReceiptService {
  static const MethodChannel _methods = MethodChannel(
    'com.sezapay.pos/receipt_overlay',
  );
  static const EventChannel _events = EventChannel(
    'com.sezapay.pos/receipt_overlay_events',
  );

  static Stream<SezaOverlayReceiptEvent>? _stream;

  static Stream<SezaOverlayReceiptEvent> get events {
    return _stream ??= _events
        .receiveBroadcastStream()
        .where((event) {
          return event is Map;
        })
        .map((event) {
          return SezaOverlayReceiptEvent.fromMap(
            event as Map<dynamic, dynamic>,
          );
        });
  }

  static Future<bool> hasOverlayPermission() async {
    final ok = await _methods.invokeMethod<bool>('hasOverlayPermission');
    return ok == true;
  }

  static Future<void> requestOverlayPermission() {
    return _methods.invokeMethod<void>('requestOverlayPermission');
  }

  static Future<bool> startOverlay() async {
    final ok = await _methods.invokeMethod<bool>('startOverlay');
    return ok == true;
  }

  static Future<bool> stopOverlay() async {
    final ok = await _methods.invokeMethod<bool>('stopOverlay');
    return ok == true;
  }
}
