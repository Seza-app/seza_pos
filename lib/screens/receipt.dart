import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:blue_thermal_printer/blue_thermal_printer.dart';
import 'package:esc_pos_utils_plus/esc_pos_utils_plus.dart';
import 'package:http/http.dart' as http;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:permission_handler/permission_handler.dart';
import 'package:printing/printing.dart';
import 'package:sunmi_printer_plus/sunmi_printer_plus.dart';

// Concrete SezaReceipt model used by printing and preview screens.
class SezaReceipt {
  final String businessName;
  final String accountLabel;
  final DateTime createdAt;
  final String agentName;
  final String resellerId;
  final String accessCode;
  final String msisdn;
  final String operatorName;
  final double clientAmountHTG;
  final double? sentAmountHTG;
  final double? receivedAmountHTG;
  final String txnId;
  final String status;

  SezaReceipt({
    required this.businessName,
    required this.accountLabel,
    required this.createdAt,
    required this.agentName,
    required this.resellerId,
    required this.accessCode,
    required this.msisdn,
    required this.operatorName,
    required this.clientAmountHTG,
    this.sentAmountHTG,
    this.receivedAmountHTG,
    required this.txnId,
    required this.status,
  });

  double get amountSent => sentAmountHTG ?? clientAmountHTG;
  double get amountReceived => receivedAmountHTG ?? clientAmountHTG;
}

/// ===============================
/// THERMAL PRINT (ESC/POS)
/// ===============================
class SezaThermalPrinter {
  static final BlueThermalPrinter _bluetoothPrinter = BlueThermalPrinter.instance;
  static const String _receiptCloudHost = String.fromEnvironment(
    'RECEIPT_CLOUD_HOST',
    defaultValue: 'api.sezapay.com',
  );

  static String? _lastBluetoothAddress;
  static String? _lastError;
  static Future<CapabilityProfile>? _capabilityProfileFuture;

  static String? get lastError => _lastError;

  static Future<bool> _isPrinterReady() async {
    final bool? bound = await SunmiPrinter.bindingPrinter();
    return bound ?? false;
  }

  static Future<bool> _ensureBluetoothPermission() async {
    if (!Platform.isAndroid) return true;
    final status = await Permission.bluetoothConnect.status;
    if (status.isGranted) return true;
    final req = await Permission.bluetoothConnect.request();
    return req.isGranted;
  }

  static String _barcodePayload(SezaReceipt r) {
    final tx = r.txnId.trim();
    if (tx.isNotEmpty) return tx;
    return r.createdAt.millisecondsSinceEpoch.toString();
  }

  static String _effectiveTxnId(SezaReceipt r) {
    final tx = r.txnId.trim();
    if (tx.isNotEmpty) return tx;
    return r.createdAt.millisecondsSinceEpoch.toString();
  }

  static String _companyForDisplay(SezaReceipt r) {
    final company = r.businessName.trim();
    if (company.isEmpty) return '';
    if (company.toLowerCase() == 'sezapay') return '';
    return company;
  }

  static Uri _electronicReceiptUri(SezaReceipt r) {
    return Uri.https(_receiptCloudHost, '/electronic-receipt', {
      'txnId': _effectiveTxnId(r),
    });
  }

  static Future<void> _storeElectronicReceipt(SezaReceipt r) async {
    try {
      final uri = Uri.https(_receiptCloudHost, '/api/electronic-receipts');
      await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'txnId': _effectiveTxnId(r),
              'businessName': r.businessName,
              'accountLabel': r.accountLabel,
              'createdAt': r.createdAt.toUtc().toIso8601String(),
              'agentName': r.agentName,
              'resellerId': r.resellerId,
              'accessCode': r.accessCode,
              'msisdn': r.msisdn.replaceAll(RegExp(r'\D'), ''),
              'operatorName': r.operatorName,
              'amountSentHTG': r.amountSent,
              'clientAmountHTG': r.clientAmountHTG,
              'amountReceivedHTG': r.amountReceived,
              'status': r.status,
            }),
          )
          .timeout(const Duration(seconds: 5));
    } catch (_) {
      // Keep printing even if cloud storage fails.
    }
  }

  static String _qrPayload(SezaReceipt r) {
    return _electronicReceiptUri(r).toString();
  }

  static Future<List<int>> _buildBytes(SezaReceipt r) async {
    _capabilityProfileFuture ??= CapabilityProfile.load();
    final profile = await _capabilityProfileFuture!;
    final generator = Generator(PaperSize.mm58, profile);
    final bytes = <int>[];

    final barcodeData = _barcodePayload(r);
    final qrData = _qrPayload(r);

    bytes.addAll(generator.reset());

    bytes.addAll(
      generator.text(
        'SezaPay',
        styles: const PosStyles(
          align: PosAlign.center,
          bold: true,
          height: PosTextSize.size2,
          width: PosTextSize.size2,
        ),
      ),
    );
    bytes.addAll(
      generator.text(
        r.accountLabel,
        styles: const PosStyles(align: PosAlign.center, bold: true),
      ),
    );
    final company = _companyForDisplay(r);
    if (company.isNotEmpty) {
      bytes.addAll(
        generator.text(
          company,
          styles: const PosStyles(align: PosAlign.center, bold: true),
        ),
      );
    }
    bytes.addAll(generator.hr());
    bytes.addAll(generator.text('Date: ${r.createdAt.toLocal()}'));
    bytes.addAll(generator.text('Agent: ${r.agentName}'));
    bytes.addAll(generator.text('Reseller: ${r.resellerId}'));
    bytes.addAll(generator.hr());
    bytes.addAll(
      generator.text(
        'Client: +${r.msisdn}',
        styles: const PosStyles(bold: true),
      ),
    );
    bytes.addAll(generator.text('Reseau: ${r.operatorName}'));
    bytes.addAll(
      generator.text(
        'ENVOYER: ${r.amountReceived.toStringAsFixed(0)}HTG',
        styles: const PosStyles(),
      ),
    );
    bytes.addAll(
      generator.text(
        'RECEVOIR: ${r.amountSent.toStringAsFixed(0)}HTG',
        styles: const PosStyles(),
      ),
    );
    bytes.addAll(generator.hr());

    final ok = r.status.toUpperCase().contains('SUCCESS');
    bytes.addAll(
      generator.text(
        ok ? 'STATUS: SUCCESS' : 'STATUS: FAILED',
        styles: PosStyles(align: PosAlign.center, bold: true, reverse: !ok),
      ),
    );

    bytes.addAll(generator.feed(1));

    try {
      bytes.addAll(
        generator.text(
          'BARCODE | QR CODE',
          styles: const PosStyles(align: PosAlign.center, bold: true),
        ),
      );
      bytes.addAll(
        generator.barcode(
          Barcode.code128(barcodeData.split('')),
          height: 70,
          textPos: BarcodeText.below,
        ),
      );
    } catch (_) {}

    try {
      bytes.addAll(generator.qrcode(qrData, size: QRSize.size7));
      bytes.addAll(generator.feed(1));
      bytes.addAll(
        generator.text(
          qrData,
          styles: const PosStyles(align: PosAlign.center),
        ),
      );
    } catch (_) {}

    bytes.addAll(generator.feed(1));
    bytes.addAll(
        generator.text(
        'Merci beaucoup',
        styles: const PosStyles(align: PosAlign.center),
      ),
    );
    bytes.addAll(generator.feed(2));
    bytes.addAll(generator.cut());
    return bytes;
  }

  static bool _looksLikePrinter(BluetoothDevice d) {
    final name = (d.name ?? '').toLowerCase();
    return name.contains('printer') ||
        name.contains('pos') ||
        name.contains('senraise') ||
        name.contains('h10');
  }

  static Future<bool> _printViaBluetooth(Uint8List bytes) async {
    if (!Platform.isAndroid) return false;

    try {
      final hasPermission = await _ensureBluetoothPermission();
      if (!hasPermission) {
        _lastError = 'Permission Bluetooth refusee. Autorisez "Nearby devices".';
        return false;
      }

      final devices = await _bluetoothPrinter.getBondedDevices();
      if (devices.isEmpty) {
        _lastError = 'Aucune imprimante Bluetooth appairee.';
        return false;
      }

      BluetoothDevice? target;
      if (_lastBluetoothAddress != null && _lastBluetoothAddress!.isNotEmpty) {
        for (final d in devices) {
          if ((d.address ?? '') == _lastBluetoothAddress) {
            target = d;
            break;
          }
        }
      }

      if (target == null) {
        for (final d in devices) {
          if (_looksLikePrinter(d)) {
            target = d;
            break;
          }
        }
      }
      target ??= devices.isEmpty ? null : devices[0];
      if (target == null) {
        _lastError = 'Aucune imprimante Bluetooth appairee.';
        return false;
      }

      final isConnected = await _bluetoothPrinter.isConnected ?? false;
      if (!isConnected) {
        await _bluetoothPrinter.connect(target);
      }

      _lastBluetoothAddress = target.address;
      await _bluetoothPrinter.writeBytes(bytes);
      return true;
    } catch (e) {
      _lastError = 'Impression Bluetooth echouee: $e';
      return false;
    }
  }

  static Future<Uint8List> _buildPdfBytes(SezaReceipt r) async {
    final doc = pw.Document();
    final barcodeData = _barcodePayload(r);
    final qrData = _qrPayload(r);

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.roll57,
        margin: const pw.EdgeInsets.all(6),
        build: (_) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              'SezaPay',
              style: pw.TextStyle(
                fontSize: 24,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
            pw.SizedBox(height: 6),
            pw.Text(
              r.accountLabel,
              style: pw.TextStyle(
                fontSize: 14,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
            if (_companyForDisplay(r).isNotEmpty) ...[
              pw.SizedBox(height: 4),
              pw.Text(
                _companyForDisplay(r),
                style: const pw.TextStyle(fontSize: 13),
              ),
            ],
            pw.Divider(),
            pw.Text('Date: ${r.createdAt.toLocal()}', style: const pw.TextStyle(fontSize: 13)),
            pw.Text('Agent: ${r.agentName}', style: const pw.TextStyle(fontSize: 13)),
            pw.Text('Reseller: ${r.resellerId}', style: const pw.TextStyle(fontSize: 13)),
            pw.Divider(),
            pw.Text(
              'Client: +${r.msisdn}',
              style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
            ),
            pw.Text('Reseau: ${r.operatorName}', style: const pw.TextStyle(fontSize: 13)),
            pw.Text(
              'ENVOYER: ${r.amountReceived.toStringAsFixed(0)}HTG',
              style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold),
            ),
            pw.Text(
              'RECEVOIR: ${r.amountSent.toStringAsFixed(0)}HTG',
              style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold),
            ),
            pw.Divider(),
            pw.Text(
              r.status.toUpperCase().contains('SUCCESS') ? 'STATUS: SUCCESS' : 'STATUS: FAILED',
              style: pw.TextStyle(fontSize: 15, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 10),
            pw.Text('BARCODE | QR CODE', style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
            pw.SizedBox(height: 6),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.BarcodeWidget(
                  barcode: pw.Barcode.code128(),
                  data: barcodeData,
                  width: 90,
                  height: 44,
                  drawText: false,
                ),
                pw.BarcodeWidget(
                  barcode: pw.Barcode.qrCode(),
                  data: qrData,
                  width: 44,
                  height: 44,
                ),
              ],
            ),
            pw.SizedBox(height: 8),
            pw.Text(qrData, style: const pw.TextStyle(fontSize: 8)),
            pw.SizedBox(height: 12),
            pw.Text('Merci beaucoup', style: const pw.TextStyle(fontSize: 13)),
          ],
        ),
      ),
    );

    return Uint8List.fromList(await doc.save());
  }

  static Future<bool> _printViaAndroidPrintService(SezaReceipt r) async {
    if (!Platform.isAndroid) return false;

    try {
      final bytes = await _buildPdfBytes(r);
      final name =
          'sezapay_receipt_${r.txnId.isEmpty ? DateTime.now().millisecondsSinceEpoch : r.txnId}.pdf';

      final info = await Printing.info();
      if (info.directPrint && info.canListPrinters) {
        final printers = await Printing.listPrinters();
        final available = printers.where((p) => p.isAvailable).toList();

        if (available.isNotEmpty) {
          Printer? preferred;
          for (final p in available) {
            final hay = '${p.name} ${p.model ?? ''} ${p.url}'.toLowerCase();
            if (hay.contains('recieptservice') ||
                hay.contains('receipt') ||
                hay.contains('thermal') ||
                hay.contains('pos') ||
                hay.contains('h10')) {
              preferred = p;
              break;
            }
          }

          if (preferred == null) {
            for (final p in available) {
              if (p.isDefault) {
                preferred = p;
                break;
              }
            }
          }
          preferred ??= available.isEmpty ? null : available[0];
          if (preferred == null) {
            _lastError = 'Aucune imprimante Android disponible.';
            return false;
          }

          final ok = await Printing.directPrintPdf(
            printer: preferred,
            name: name,
            format: PdfPageFormat.roll57,
            onLayout: (_) async => bytes,
          );

          if (ok) return true;
          _lastError = 'Direct print annule ou refuse.';
        }
      }

      final ok = await Printing.layoutPdf(
        name: name,
        format: PdfPageFormat.roll57,
        onLayout: (_) async => bytes,
      );

      if (ok) return true;
      _lastError = 'PrintService annule ou refuse.';
      return false;
    } catch (e) {
      _lastError = 'Android PrintService echoue: $e';
      return false;
    }
  }

  static Future<bool> printReceipt(SezaReceipt r) async {
    _lastError = null;
    await _storeElectronicReceipt(r);

    final bytes = Uint8List.fromList(await _buildBytes(r));

    // Try Android PrintService first (works for many built-in POS printer services).
    final androidServicePrinted = await _printViaAndroidPrintService(r);
    if (androidServicePrinted) return true;

    // Then try integrated Sunmi-style printer.
    try {
      if (await _isPrinterReady()) {
        await SunmiPrinter.initPrinter();
        await SunmiPrinter.printRawData(bytes);
        return true;
      }
    } catch (e) {
      _lastError = 'Impression interne indisponible: $e';
    }

    // Final fallback for paired Bluetooth ESC/POS printers.
    final btPrinted = await _printViaBluetooth(bytes);
    if (btPrinted) return true;

    if (_lastError == null || _lastError!.isEmpty) {
      _lastError = 'Aucune methode d\'impression disponible.';
    }

    return false;
  }
}
