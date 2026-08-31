import 'package:flutter_test/flutter_test.dart';
import 'package:seza_pos/payments/payment_lifecycle.dart';

void main() {
  test('SezaPay lifecycle accepts only ordered financial transitions', () {
    expect(
      isSezaPaymentTransitionAllowed(
        SezaPaymentStatus.created,
        SezaPaymentStatus.paymentInitiated,
      ),
      isTrue,
    );
    expect(
      isSezaPaymentTransitionAllowed(
        SezaPaymentStatus.paymentInitiated,
        SezaPaymentStatus.routing,
      ),
      isTrue,
    );
    expect(
      isSezaPaymentTransitionAllowed(
        SezaPaymentStatus.authorized,
        SezaPaymentStatus.capturePending,
      ),
      isTrue,
    );
    expect(
      isSezaPaymentTransitionAllowed(
        SezaPaymentStatus.created,
        SezaPaymentStatus.settled,
      ),
      isFalse,
    );
    expect(
      isSezaPaymentTransitionAllowed(
        SezaPaymentStatus.completed,
        SezaPaymentStatus.reconciliationPending,
      ),
      isTrue,
    );
  });
}
