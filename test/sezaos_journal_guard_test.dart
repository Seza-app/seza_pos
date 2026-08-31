import 'package:flutter_test/flutter_test.dart';
import 'package:seza_pos/sezaos/journal.dart';

void main() {
  test('journal requires the durable payment transition order', () {
    expect(
      isJournalTransitionAllowed(null, JournalPaymentState.created),
      isTrue,
    );
    expect(
      isJournalTransitionAllowed(
        JournalPaymentState.created,
        JournalPaymentState.submitted,
      ),
      isTrue,
    );
    expect(
      isJournalTransitionAllowed(
        JournalPaymentState.submitted,
        JournalPaymentState.approved,
      ),
      isTrue,
    );
    expect(
      isJournalTransitionAllowed(
        JournalPaymentState.approved,
        JournalPaymentState.synced,
      ),
      isTrue,
    );
  });

  test('journal cannot approve or sync early', () {
    expect(
      isJournalTransitionAllowed(
        JournalPaymentState.created,
        JournalPaymentState.approved,
      ),
      isFalse,
    );
    expect(
      isJournalTransitionAllowed(
        JournalPaymentState.submitted,
        JournalPaymentState.synced,
      ),
      isFalse,
    );
  });

  test('terminal journal states cannot be changed', () {
    for (final terminalState in [
      JournalPaymentState.synced,
      JournalPaymentState.failed,
      JournalPaymentState.cancelled,
    ]) {
      expect(
        isJournalTransitionAllowed(terminalState, JournalPaymentState.approved),
        isFalse,
      );
    }
  });
}
