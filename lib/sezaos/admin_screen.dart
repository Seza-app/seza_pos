import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'journal.dart';
import 'runtime.dart';

Future<bool> requireSezaOsPaymentReady(BuildContext context) async {
  final runtime = SezaOsRuntime.instance;
  final ready = await runtime.requirePaymentReady();
  if (!context.mounted || ready) return ready;
  final failure = runtime.report.primaryFailure;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(
        '${failure?.reason ?? 'Merchant readiness failed'} '
        '(${failure?.supportCode ?? 'SZ-READINESS-001'})',
      ),
    ),
  );
  return false;
}

Future<void> openProtectedSezaOsAdmin(
  BuildContext context, {
  NavigatorState? navigator,
}) async {
  final runtime = SezaOsRuntime.instance;
  await runtime.initialize();
  if (!context.mounted) return;
  var authorized = await runtime.managedDeviceAuthorized();
  if (!authorized) {
    final hasPin = await runtime.hasAdminPin();
    if (!context.mounted) return;
    if (!hasPin) {
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('SezaOS Admin not provisioned'),
          content: const Text(
            'Sign in again with the merchant PIN or use managed-device '
            'authorization before opening SezaOS Admin.',
          ),
          actions: [
            TextButton(
              onPressed: runtime.platform.contactSupport,
              child: const Text('Contact Support'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Close'),
            ),
          ],
        ),
      );
      return;
    }
    authorized = await _verifyPin(context, runtime);
  }
  if (!authorized || !context.mounted) return;
  final route = MaterialPageRoute<void>(
    builder: (_) => SezaOsAdminScreen(runtime: runtime),
  );
  if (navigator != null) {
    await navigator.push(route);
  } else {
    await Navigator.of(context).push(route);
  }
}

/// Named-route entry point. It preserves the same PIN or managed-device gate
/// used by in-app admin actions, rather than exposing the admin UI directly.
class SezaOsAdminRoute extends StatefulWidget {
  const SezaOsAdminRoute({super.key, required this.runtime});
  final SezaOsRuntime runtime;
  @override
  State<SezaOsAdminRoute> createState() => _SezaOsAdminRouteState();
}

class _SezaOsAdminRouteState extends State<SezaOsAdminRoute> {
  bool _checking = true;
  bool _allowed = false;
  @override
  void initState() {
    super.initState();
    _authorize();
  }

  Future<void> _authorize() async {
    await widget.runtime.initialize();
    if (!mounted) return;
    var allowed = await widget.runtime.managedDeviceAuthorized();
    if (!allowed && await widget.runtime.hasAdminPin() && mounted) {
      allowed = await _verifyPin(context, widget.runtime);
    }
    if (mounted) {
      setState(() {
        _allowed = allowed;
        _checking = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_checking) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_allowed) return SezaOsAdminScreen(runtime: widget.runtime);
    return Scaffold(
      appBar: AppBar(title: const Text('SezaOS Admin')),
      body: const Center(child: Text('Admin access was not authorized.')),
    );
  }
}

Future<bool> _verifyPin(BuildContext context, SezaOsRuntime runtime) async {
  final controller = TextEditingController();
  String? error;
  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) => StatefulBuilder(
      builder: (context, setState) => AlertDialog(
        title: const Text('SezaOS Admin'),
        content: TextField(
          controller: controller,
          autofocus: true,
          obscureText: true,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: InputDecoration(labelText: 'Admin PIN', errorText: error),
          onSubmitted: (_) async {
            final valid = await runtime.verifyAdminPin(controller.text);
            if (!dialogContext.mounted) return;
            if (valid) {
              Navigator.pop(dialogContext, true);
            } else {
              setState(() => error = 'Incorrect PIN');
            }
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              final valid = await runtime.verifyAdminPin(controller.text);
              if (!dialogContext.mounted) return;
              if (valid) {
                Navigator.pop(dialogContext, true);
              } else {
                setState(() => error = 'Incorrect PIN');
              }
            },
            child: const Text('Open'),
          ),
        ],
      ),
    ),
  );
  controller.dispose();
  return result == true;
}

class MerchantServicesUnavailable extends StatelessWidget {
  const MerchantServicesUnavailable({
    super.key,
    required this.runtime,
    this.navigator,
    this.onSignOut,
  });

  final SezaOsRuntime runtime;
  final NavigatorState? navigator;
  final Future<void> Function()? onSignOut;

  @override
  Widget build(BuildContext context) {
    final failure = runtime.report.primaryFailure;
    return ColoredBox(
      color: const Color(0xFFF3F6F8),
      child: SafeArea(
        child: Material(
          color: Colors.transparent,
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              const SizedBox(height: 28),
              const Icon(
                Icons.lock_outline,
                color: Color(0xFFB42318),
                size: 64,
              ),
              const SizedBox(height: 18),
              const Text(
                'Merchant services unavailable',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Color(0xFF122B45),
                  fontSize: 28,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                failure?.reason ?? 'A critical readiness check failed.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Color(0xFF25384B)),
              ),
              const SizedBox(height: 8),
              SelectableText(
                'Support code: '
                '${failure?.supportCode ?? 'SZ-READINESS-001'}',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Color(0xFF122B45),
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 22),
              FilledButton.icon(
                onPressed: runtime.checking ? null : runtime.retryReadiness,
                icon: const Icon(Icons.refresh),
                label: const Text('Retry'),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: runtime.platform.contactSupport,
                icon: const Icon(Icons.support_agent),
                label: const Text('Contact Support'),
              ),
              if (onSignOut != null) ...[
                const SizedBox(height: 10),
                TextButton.icon(
                  onPressed: onSignOut,
                  icon: const Icon(Icons.logout),
                  label: const Text('Sign out'),
                ),
              ],
              const Divider(height: 36),
              const Text(
                'Recovery tools',
                style: TextStyle(
                  color: Color(0xFF122B45),
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                ),
              ),
              ListTile(
                leading: const Icon(Icons.wifi),
                title: const Text('Wi-Fi guidance'),
                subtitle: const Text('Open Android Wi-Fi settings'),
                onTap: runtime.platform.openWifiSettings,
              ),
              ListTile(
                leading: const Icon(Icons.system_update),
                title: const Text('App update'),
                subtitle: const Text('Open the SezaPay update page'),
                onTap: runtime.platform.openAppUpdate,
              ),
              ListTile(
                leading: const Icon(Icons.monitor_heart_outlined),
                title: const Text('Support diagnostics'),
                subtitle: const Text('View sanitized local diagnostic events'),
                onTap: () async {
                  final nav = navigator;
                  if (nav == null) return;
                  await nav.push<void>(
                    MaterialPageRoute(
                      builder: (_) =>
                          SupportDiagnosticsScreen(runtime: runtime),
                    ),
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.admin_panel_settings_outlined),
                title: const Text('SezaOS Admin'),
                subtitle: const Text('PIN or managed-device access required'),
                onTap: () =>
                    openProtectedSezaOsAdmin(context, navigator: navigator),
              ),
              const SizedBox(height: 16),
              const Text(
                'No payment can be created, approved, or marked synced while '
                'readiness is blocked.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Color(0xFF25384B)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class SezaOsAdminScreen extends StatelessWidget {
  const SezaOsAdminScreen({super.key, required this.runtime});

  final SezaOsRuntime runtime;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: runtime,
      builder: (context, _) => Scaffold(
        appBar: AppBar(title: const Text('SezaOS Admin')),
        body: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            SwitchListTile(
              title: const Text('Launch SezaPay after device boot'),
              subtitle: const Text(
                'Optional. SezaPay remains a normal app, not the HOME launcher.',
              ),
              value: runtime.launchOnBoot,
              onChanged: runtime.setLaunchOnBoot,
            ),
            ListTile(
              leading: Icon(
                runtime.lastSyncError == null
                    ? Icons.cloud_done_outlined
                    : Icons.cloud_off_outlined,
                color: runtime.lastSyncError == null
                    ? const Color(0xFF0A7A5A)
                    : const Color(0xFFB42318),
              ),
              title: Text(
                runtime.sessionBound
                    ? 'Backend session connected'
                    : 'Backend session disconnected',
              ),
              subtitle: Text(
                runtime.lastSyncError ??
                    '${runtime.pendingOutboxCount} journal events pending',
              ),
              trailing: runtime.syncing
                  ? const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : IconButton(
                      tooltip: 'Sync journal now',
                      onPressed: runtime.sessionBound
                          ? runtime.syncOutbox
                          : null,
                      icon: const Icon(Icons.sync),
                    ),
            ),
            const Divider(),
            ...runtime.report.checks.map(
              (check) => ListTile(
                leading: Icon(
                  check.passed ? Icons.check_circle : Icons.error,
                  color: check.passed
                      ? const Color(0xFF0A7A5A)
                      : const Color(0xFFB42318),
                ),
                title: Text(check.code.label),
                subtitle: Text(check.reason),
                trailing: check.passed ? null : Text(check.supportCode),
              ),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: runtime.retryReadiness,
              icon: const Icon(Icons.refresh),
              label: const Text('Run readiness checks'),
            ),
            OutlinedButton.icon(
              onPressed: () => Navigator.of(context).push<void>(
                MaterialPageRoute(
                  builder: (_) => SupportDiagnosticsScreen(runtime: runtime),
                ),
              ),
              icon: const Icon(Icons.monitor_heart_outlined),
              label: const Text('View diagnostics'),
            ),
          ],
        ),
      ),
    );
  }
}

class SupportDiagnosticsScreen extends StatelessWidget {
  const SupportDiagnosticsScreen({super.key, required this.runtime});

  final SezaOsRuntime runtime;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Support diagnostics')),
      body: FutureBuilder<List<DiagnosticRecord>>(
        future: runtime.journal.recentDiagnostics(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final records = snapshot.data!;
          if (records.isEmpty) {
            return const Center(child: Text('No diagnostic events recorded.'));
          }
          return ListView.separated(
            itemCount: records.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final record = records[index];
              return ListTile(
                title: Text('${record.level}: ${record.event}'),
                subtitle: Text(record.occurredAt.toLocal().toString()),
                trailing: record.supportCode == null
                    ? null
                    : Text(record.supportCode!),
              );
            },
          );
        },
      ),
    );
  }
}
