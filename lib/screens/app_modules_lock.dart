part of 'app_modules.dart';

class FlutterSecureStorage {
  final Map<String, String> _storage = {};
  Future<void> write({required String key, required String value}) async =>
      _storage[key] = value;
  Future<String?> read({required String key}) async => _storage[key];
  Future<void> delete({required String key}) async => _storage.remove(key);
}

class AuthenticationOptions {
  final bool stickyAuth;
  final bool biometricOnly;
  const AuthenticationOptions({
    this.stickyAuth = false,
    this.biometricOnly = true,
  });
}

class LocalAuthentication {
  Future<bool> isDeviceSupported() async => false;
  Future<bool> get canCheckBiometrics async => false;
  Future<bool> authenticate({
    required String localizedReason,
    AuthenticationOptions? options,
  }) async => false;
}

class AppLock {
  static final FlutterSecureStorage _storage = FlutterSecureStorage();
  static const String _pinKey = "app_lock_pin";
  static final LocalAuthentication _auth = LocalAuthentication();

  static Future<void> ensurePinSet(String pin) async {
    final existing = await _storage.read(key: _pinKey);
    if (existing == null || existing.isEmpty) {
      await _storage.write(key: _pinKey, value: pin);
    }
  }

  static Future<bool> hasPin() async {
    final v = await _storage.read(key: _pinKey);
    return v != null && v.isNotEmpty;
  }

  static Future<bool> checkPin(String pin) async {
    final saved = await _storage.read(key: _pinKey);
    return saved != null && saved == pin;
  }

  static Future<bool> biometricUnlock() async {
    try {
      final can =
          await _auth.isDeviceSupported() || await _auth.canCheckBiometrics;
      if (!can) return false;
      return _auth.authenticate(
        localizedReason: "Déverrouiller Compte-Entreprise",
        options: const AuthenticationOptions(
          stickyAuth: true,
          biometricOnly: false,
        ),
      );
    } catch (_) {
      return false;
    }
  }
}

// =====================================================
// ✅ Lock screen
// =====================================================
class LockScreen extends StatefulWidget {
  const LockScreen({super.key});

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  final _pin = TextEditingController();
  String? _err;
  bool _busy = false;

  @override
  void dispose() {
    _pin.dispose();
    super.dispose();
  }

  Future<void> _unlockPin() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _err = null;
    });

    final ok = await AppLock.checkPin(_pin.text.trim());

    if (!mounted) return;

    if (ok) {
      Navigator.pop(context, true);
    } else {
      setState(() {
        _busy = false;
        _err = "PIN incorrect";
      });
      await FeedbackFX.fail();
    }
  }

  Future<void> _unlockBio() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _err = null;
    });

    final ok = await AppLock.biometricUnlock();

    if (!mounted) return;

    if (ok) {
      Navigator.pop(context, true);
    } else {
      setState(() {
        _busy = false;
        _err = "Biométrie refusée / indisponible";
      });
      await FeedbackFX.fail();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF020617),
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF0B1220),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFF1E293B)),
                boxShadow: const [
                  BoxShadow(
                    color: Colors.black54,
                    blurRadius: 22,
                    offset: Offset(0, 14),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    "Compte-Entreprise",
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFFE5E7EB),
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    "Déverrouillage requis",
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF94A3B8),
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _pin,
                    obscureText: true,
                    keyboardType: TextInputType.number,
                    style: const TextStyle(
                      color: Color(0xFFE5E7EB),
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                    ),
                    decoration: InputDecoration(
                      hintText: "PIN",
                      hintStyle: const TextStyle(
                        color: Color(0xFF64748B),
                        fontWeight: FontWeight.w800,
                      ),
                      errorText: _err,
                      filled: true,
                      fillColor: const Color(0xFF0A1020),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 14,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: Color(0xFF1E293B)),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(
                          color: Color(0xFF10A5FF),
                          width: 1.6,
                        ),
                      ),
                    ),
                    onSubmitted: (_) => _unlockPin(),
                  ),
                  const SizedBox(height: 12),
                  Opacity(
                    opacity: _busy ? 0.6 : 1,
                    child: InkWell(
                      onTap: _busy ? null : _unlockPin,
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        height: 52,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          gradient: const LinearGradient(
                            colors: [Color(0xFF10A5FF), Color(0xFF6366F1)],
                            begin: Alignment.centerLeft,
                            end: Alignment.centerRight,
                          ),
                        ),
                        child: Center(
                          child: _busy
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Text(
                                  "Déverrouiller",
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 16,
                                  ),
                                ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextButton(
                    onPressed: _busy ? null : _unlockBio,
                    child: const Text(
                      "FaceID / TouchID",
                      style: TextStyle(
                        color: Color(0xFF93C5FD),
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}


