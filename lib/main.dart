import 'dart:async';

import 'package:flutter/material.dart';

import 'product/product_identity.dart';
import 'screens/sezarea_consumer_screen.dart';
import 'screens/airport_kiosk_entry_screen.dart';
import 'screens/app_modules.dart'
    show ResellerTrackingService, ServiceMenuScreen;
import 'sezaos/admin_screen.dart';
import 'sezaos/runtime.dart';
import 'screens/login_screen.dart';
import 'session/auth_session_store.dart';

void main() {
  runApp(
    _isAirportKioskBuild
        ? const SezaAirportKioskApp()
        : configuredSezaProduct == SezaProduct.sezaReaConsumer
        ? const SezaReaApp()
        : const SezaPosApp(),
  );
}

/// A standalone, local-web entry point for the Airport Connect flight board.
/// This is intentionally separate from both the merchant POS and the default
/// consumer Sezarea product.
const _isAirportKioskBuild =
    String.fromEnvironment('SEZA_ENTRY', defaultValue: '') == 'airport_kiosk';

class SezaAirportKioskApp extends StatelessWidget {
  const SezaAirportKioskApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Sezarea Kiosk',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF0EA5E9)),
      useMaterial3: true,
    ),
    home: const AirportKioskEntryScreen(),
  );
}

/// Default consumer build. The POS must be selected explicitly with
/// `--dart-define=SEZA_PRODUCT=sezapay`.
/// It deliberately does not start merchant POS services or expose their routes.
class SezaReaApp extends StatelessWidget {
  const SezaReaApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Sezarea',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      brightness: Brightness.light,
      scaffoldBackgroundColor: const Color(0xFFF7F9FD),
      colorScheme: const ColorScheme.light(
        primary: Color(0xFF1256D8),
        secondary: Color(0xFF159A87),
      ),
      fontFamily: 'SF Pro Text',
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 13,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFE1E8F3)),
        ),
        disabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFE1E8F3)),
        ),
      ),
    ),
    home: const SezaReaConsumerScreen(),
  );
}

class SezaPosApp extends StatefulWidget {
  const SezaPosApp({super.key, this.startSezaOs = true});

  final bool startSezaOs;

  static final navigatorKey = GlobalKey<NavigatorState>();

  @override
  State<SezaPosApp> createState() => _SezaPosAppState();
}

/// Named entry point for the primary merchant dashboard.
class MainDashboardRoute extends StatelessWidget {
  const MainDashboardRoute({super.key});

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: AuthSessionStore.load(),
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      final session = snapshot.data;
      if (session == null) return const LoginScreen();
      return ServiceMenuScreen(
        resellerId: session.resellerId,
        agentName: session.agentName,
        accessCode: session.accessCode,
        token: session.token,
        sessionToken: session.sessionToken,
        canTransfer: session.canTransfer,
        serviceAccess: session.serviceAccess,
        walletBalanceHTG: session.walletBalanceHTG,
      );
    },
  );
}

class _SezaPosAppState extends State<SezaPosApp> {
  final SezaOsRuntime _sezaOs = SezaOsRuntime.instance;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.startSezaOs) {
        unawaited(
          Future<void>.delayed(
            const Duration(milliseconds: 500),
            _sezaOs.initialize,
          ),
        );
      }
    });
  }

  Future<void> _signOutFromReadiness() async {
    final session = await AuthSessionStore.load();
    if (session != null) {
      await ResellerTrackingService.stop(
        token: session.token,
        sessionToken: session.sessionToken,
        resellerId: session.resellerId,
      );
    }
    await _sezaOs.unbindAuthenticatedSession();
    await AuthSessionStore.clear();
    SezaPosApp.navigatorKey.currentState?.pushNamedAndRemoveUntil(
      '/login',
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: SezaPosApp.navigatorKey,
      title: 'SezaPay Merchant POS',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF050816),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFF10A5FF),
          secondary: Color(0xFF38BDF8),
        ),
        fontFamily: 'SF Pro Text',
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFF020617),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 10,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: Color(0xFF1E293B)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: Color(0xFF1E293B)),
          ),
        ),
      ),
      // Flutter web supplies the requested route in the URL fragment. Keep
      // login as the safe default, but allow the locally hosted dashboard URL.
      initialRoute: Uri.base.fragment == '/dashboard' ? '/dashboard' : '/login',
      builder: (context, child) => AnimatedBuilder(
        animation: _sezaOs,
        builder: (context, _) => Stack(
          children: [
            child ?? const SizedBox.shrink(),
            if (widget.startSezaOs &&
                _sezaOs.initialized &&
                _sezaOs.merchantServicesBlocked)
              Positioned.fill(
                child: MerchantServicesUnavailable(
                  runtime: _sezaOs,
                  navigator: SezaPosApp.navigatorKey.currentState,
                  onSignOut: _signOutFromReadiness,
                ),
              ),
          ],
        ),
      ),
      routes: {
        '/login': (_) => const LoginScreen(),
        '/dashboard': (_) => const MainDashboardRoute(),
        '/sezaos/admin': (_) => SezaOsAdminRoute(runtime: _sezaOs),
        // '/resellerHome' is navigated via MaterialPageRoute with args
        '/resellerHome': (_) => const Placeholder(), // not used directly
      },
    );
  }
}
