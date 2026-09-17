/// Presentation model for the strictly test-build-only H10 synthetic flow.
/// It is constructed only from the durable-operation response, never from
/// HTTP success alone.
class H10TestResult {
  const H10TestResult({
    required this.transactionId,
    required this.idempotencyKey,
    required this.finalStatus,
    required this.executionStatus,
    required this.scenario,
    required this.replayed,
  });

  factory H10TestResult.fromResponse(
    Map<String, dynamic> response, {
    required String requestedIdempotencyKey,
  }) {
    return H10TestResult(
      transactionId: (response['transaction_id'] ?? '').toString(),
      idempotencyKey: requestedIdempotencyKey,
      finalStatus: (response['final_status'] ?? '').toString(),
      executionStatus: (response['execution_status'] ?? '').toString(),
      scenario: (response['scenario'] ?? '').toString(),
      replayed: response['replayed'] == true,
    );
  }

  final String transactionId;
  final String idempotencyKey;
  final String finalStatus;
  final String executionStatus;
  final String scenario;
  final bool replayed;

  String get title {
    if (replayed) return 'H10 TEST — IDEMPOTENT REPLAY';
    if (scenario == 'SIMULATED_ERROR') return 'H10 TEST — SIMULATED ERROR';
    return 'H10 TEST — SUCCESS';
  }

  String get resultLabel => replayed
      ? 'No new execution occurred'
      : scenario == 'SIMULATED_ERROR'
      ? 'FAILED'
      : executionStatus;
}
