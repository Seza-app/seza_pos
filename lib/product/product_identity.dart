/// Canonical product identities. Shared infrastructure intentionally does not
/// use these names: it can serve either product without becoming product UI.
enum SezaProduct { sezaPayMerchant, sezaReaConsumer }

extension SezaProductIdentity on SezaProduct {
  String get displayName => switch (this) {
    SezaProduct.sezaPayMerchant => 'SezaPay',
    SezaProduct.sezaReaConsumer => 'Sezarea',
  };

  String get audience => switch (this) {
    SezaProduct.sezaPayMerchant => 'Merchants and POS staff',
    SezaProduct.sezaReaConsumer => 'Consumers and customers',
  };

  bool get isMerchantProduct => this == SezaProduct.sezaPayMerchant;
}

const _configuredProductName = String.fromEnvironment(
  'SEZA_PRODUCT',
  defaultValue: 'sezarea',
);

/// Sezarea is the public/default app. The merchant POS is available only when
/// a build explicitly opts into `SEZA_PRODUCT=sezapay`.
const configuredSezaProduct = _configuredProductName == 'sezapay'
    ? SezaProduct.sezaPayMerchant
    : SezaProduct.sezaReaConsumer;
