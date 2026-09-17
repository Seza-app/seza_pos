/// Selects the Seza backend at build time without placing credentials in the app.
///
/// The hosted merchant backend remains the production default. For a USB-connected
/// Android device, use `adb reverse tcp:9090 tcp:9090` and build with
/// `--dart-define=SEZA_API_BASE_URL=http://127.0.0.1:9090`.
abstract final class SezaBackendConfig {
  static const String apiBase = String.fromEnvironment(
    'SEZA_API_BASE_URL',
    defaultValue: String.fromEnvironment(
      'API_BASE',
      defaultValue: String.fromEnvironment(
        'SEZA_API_BASE',
        defaultValue: 'https://api.seza.cash',
      ),
    ),
  );

  /// Compiled out unless a local/test build explicitly opts in.
  static const bool h10MockTopupEnabled = bool.fromEnvironment(
    'SEZA_ENABLE_H10_MOCK_TOPUP',
    defaultValue: false,
  );
}
