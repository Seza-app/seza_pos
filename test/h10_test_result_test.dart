import 'package:flutter_test/flutter_test.dart';
import 'package:seza_pos/payments/h10_test_result.dart';

void main() {
  H10TestResult parse(Map<String, dynamic> body, {String key = 'test-key'}) =>
      H10TestResult.fromResponse(body, requestedIdempotencyKey: key);

  test('H10 SUCCESS is derived from the durable response', () {
    final result = parse({
      'transaction_id': 'tx-success',
      'scenario': 'SUCCESS',
      'final_status': 'SIMULATED_SUCCESS',
      'execution_status': 'COMPLETED',
      'replayed': false,
    });
    expect(result.title, 'H10 TEST — SUCCESS');
    expect(result.resultLabel, 'COMPLETED');
  });

  test('H10 SIMULATED_ERROR is visibly a failure result', () {
    final result = parse({
      'transaction_id': 'tx-error',
      'scenario': 'SIMULATED_ERROR',
      'final_status': 'SIMULATED_ERROR',
      'execution_status': 'FAILED',
      'replayed': false,
    });
    expect(result.title, 'H10 TEST — SIMULATED ERROR');
    expect(result.resultLabel, 'FAILED');
  });

  test('H10 replay visibly identifies the original durable operation', () {
    final result = parse({
      'transaction_id': 'tx-original',
      'scenario': 'SUCCESS',
      'final_status': 'SIMULATED_SUCCESS',
      'execution_status': 'COMPLETED',
      'replayed': true,
    }, key: 'reused-key');
    expect(result.title, 'H10 TEST — IDEMPOTENT REPLAY');
    expect(result.transactionId, 'tx-original');
    expect(result.idempotencyKey, 'reused-key');
    expect(result.resultLabel, 'No new execution occurred');
  });
}
