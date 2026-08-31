enum SezaPaymentStatus {
  created,
  paymentInitiated,
  routing,
  authorizationPending,
  authorized,
  capturePending,
  captured,
  settlementPending,
  settled,
  completed,
  failed,
  declined,
  cancelled,
  expired,
  reversed,
  refunded,
  partiallyRefunded,
  disputed,
  reconciliationPending,
  reconciled,
}

enum SezaAcceptanceState { localAccepted, serverConfirmed, settled }

bool isSezaPaymentTransitionAllowed(
  SezaPaymentStatus? previous,
  SezaPaymentStatus next,
) {
  final allowed = switch (previous) {
    null => const {SezaPaymentStatus.created},
    SezaPaymentStatus.created => const {
      SezaPaymentStatus.paymentInitiated,
      SezaPaymentStatus.cancelled,
      SezaPaymentStatus.expired,
    },
    SezaPaymentStatus.paymentInitiated => const {
      SezaPaymentStatus.routing,
      SezaPaymentStatus.failed,
      SezaPaymentStatus.cancelled,
      SezaPaymentStatus.expired,
    },
    SezaPaymentStatus.routing => const {
      SezaPaymentStatus.authorizationPending,
      SezaPaymentStatus.failed,
      SezaPaymentStatus.cancelled,
      SezaPaymentStatus.expired,
    },
    SezaPaymentStatus.authorizationPending => const {
      SezaPaymentStatus.authorized,
      SezaPaymentStatus.failed,
      SezaPaymentStatus.declined,
      SezaPaymentStatus.cancelled,
      SezaPaymentStatus.expired,
    },
    SezaPaymentStatus.authorized => const {
      SezaPaymentStatus.capturePending,
      SezaPaymentStatus.cancelled,
      SezaPaymentStatus.expired,
    },
    SezaPaymentStatus.capturePending => const {
      SezaPaymentStatus.captured,
      SezaPaymentStatus.failed,
    },
    SezaPaymentStatus.captured => const {
      SezaPaymentStatus.settlementPending,
      SezaPaymentStatus.reconciliationPending,
      SezaPaymentStatus.reversed,
      SezaPaymentStatus.refunded,
      SezaPaymentStatus.partiallyRefunded,
      SezaPaymentStatus.disputed,
    },
    SezaPaymentStatus.settlementPending => const {
      SezaPaymentStatus.settled,
      SezaPaymentStatus.reconciliationPending,
      SezaPaymentStatus.failed,
      SezaPaymentStatus.disputed,
    },
    SezaPaymentStatus.settled => const {
      SezaPaymentStatus.completed,
      SezaPaymentStatus.reconciliationPending,
      SezaPaymentStatus.reversed,
      SezaPaymentStatus.refunded,
      SezaPaymentStatus.partiallyRefunded,
      SezaPaymentStatus.disputed,
    },
    SezaPaymentStatus.partiallyRefunded => const {
      SezaPaymentStatus.partiallyRefunded,
      SezaPaymentStatus.refunded,
      SezaPaymentStatus.disputed,
    },
    SezaPaymentStatus.completed => const {
      SezaPaymentStatus.reconciliationPending,
      SezaPaymentStatus.reversed,
      SezaPaymentStatus.refunded,
      SezaPaymentStatus.partiallyRefunded,
      SezaPaymentStatus.disputed,
    },
    SezaPaymentStatus.reconciliationPending => const {
      SezaPaymentStatus.reconciled,
      SezaPaymentStatus.completed,
      SezaPaymentStatus.failed,
    },
    SezaPaymentStatus.reconciled => const {
      SezaPaymentStatus.reversed,
      SezaPaymentStatus.refunded,
      SezaPaymentStatus.partiallyRefunded,
      SezaPaymentStatus.disputed,
    },
    SezaPaymentStatus.failed ||
    SezaPaymentStatus.declined ||
    SezaPaymentStatus.cancelled ||
    SezaPaymentStatus.expired ||
    SezaPaymentStatus.reversed ||
    SezaPaymentStatus.refunded ||
    SezaPaymentStatus.disputed => const <SezaPaymentStatus>{},
  };
  return allowed.contains(next);
}
