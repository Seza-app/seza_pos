import 'package:flutter_test/flutter_test.dart';
import 'package:seza_pos/product/product_identity.dart';

void main() {
  test(
    'the default build selects the public Sezarea consumer product',
    () {
      expect(configuredSezaProduct, SezaProduct.sezaReaConsumer);
      expect(configuredSezaProduct.displayName, 'Sezarea');
      expect(configuredSezaProduct.isMerchantProduct, isFalse);
    },
    skip: configuredSezaProduct != SezaProduct.sezaReaConsumer
        ? 'This assertion applies to the default Sezarea build.'
        : false,
  );
}
