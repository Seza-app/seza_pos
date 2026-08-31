/// Consumer-facing display models. These are deliberately separate from the
/// merchant POS and contain only safe display data; they never hold a PAN,
/// CVV, card token, issuer credential, or client-authoritative balance.
enum SezaReaCardStatus { notIssued, active, frozen, suspended, closed }

class SezaReaBalanceSnapshot {
  const SezaReaBalanceSnapshot({
    required this.usdMinor,
    required this.htgMinor,
    required this.isConnected,
  });

  final int usdMinor;
  final int htgMinor;
  final bool isConnected;

  int get totalAvailableMinor => usdMinor + htgMinor;
}

class SezaReaDigitalCard {
  const SezaReaDigitalCard({
    required this.status,
    this.maskedNumber,
    this.expirationLabel,
    this.programName,
    this.issuerName,
    this.networkName,
    this.onlinePaymentsEnabled = false,
    this.offlinePaymentsEnabled = false,
  });

  final SezaReaCardStatus status;
  final String? maskedNumber;
  final String? expirationLabel;
  final String? programName;
  final String? issuerName;
  final String? networkName;
  final bool onlinePaymentsEnabled;
  final bool offlinePaymentsEnabled;

  bool get isIssued => status != SezaReaCardStatus.notIssued;
}

/// The current consumer surface intentionally starts in an unconnected state.
/// A future authenticated account API may populate this only from server-side
/// ledger/account data and an authorized card-program adapter.
const sezaReaPreviewBalance = SezaReaBalanceSnapshot(
  usdMinor: 0,
  htgMinor: 0,
  isConnected: false,
);

const sezaReaPreviewCard = SezaReaDigitalCard(
  status: SezaReaCardStatus.notIssued,
);
