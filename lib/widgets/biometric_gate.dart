import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../providers/accountability_settings_provider.dart';
import '../services/biometric_service.dart';

/// Wraps the entire app. When biometricLock is ON and the app is
/// opened / resumed from background, it shows a lock screen and
/// calls LocalAuthentication before revealing content.
class BiometricGate extends ConsumerStatefulWidget {
  final Widget child;
  const BiometricGate({super.key, required this.child});

  @override
  ConsumerState<BiometricGate> createState() => _BiometricGateState();
}

class _BiometricGateState extends ConsumerState<BiometricGate>
    with WidgetsBindingObserver {
  /// Whether the app is currently showing the lock screen.
  bool _locked = false;

  /// Whether we are mid-authentication (avoid double-trigger).
  bool _authenticating = false;

  /// Track when we went to background so we know to re-lock on resume.
  bool _wentToBackground = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Delay slightly so providers are loaded before we check the pref.
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkOnLaunch());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // ── App lifecycle ────────────────────────────────────────────────

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (_authenticating) return;
    final biometricEnabled =
        ref.read(accountabilitySettingsProvider).biometricLock;
    if (!biometricEnabled) return;

    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _wentToBackground = true;
    }

    if (state == AppLifecycleState.resumed && _wentToBackground) {
      _wentToBackground = false;
      _lock();
    }
  }

  // ── Lock / unlock helpers ────────────────────────────────────────

  Future<void> _checkOnLaunch() async {
    final prefs = await SharedPreferences.getInstance();
    final enabled = prefs.getBool('forge_acc_biometricLock') ??
        ref.read(accountabilitySettingsProvider).biometricLock;
    if (!mounted || !enabled) return;
    _lock();
  }

  void _lock() {
    if (_locked) return;
    setState(() => _locked = true);
    _authenticate();
  }

  Future<void> _authenticate() async {
    if (_authenticating) return;
    setState(() => _authenticating = true);

    final result = await BiometricService.instance.authenticate(
      reason: 'Verify your identity to access FORGE',
    );

    if (!mounted) return;
    setState(() => _authenticating = false);

    switch (result) {
      case BiometricResult.success:
        setState(() => _locked = false);
        break;

      case BiometricResult.notAvailable:
        // Biometrics not set up — unlock and warn
        setState(() => _locked = false);
        _showSnack(
          'Biometric lock is on but no biometrics are enrolled on this device.',
        );
        break;

      case BiometricResult.lockedOut:
        // Stay locked, show message
        _showSnack('Too many failed attempts. Try again later.');
        break;

      case BiometricResult.cancelled:
      case BiometricResult.failure:
        // Stay on lock screen — user can retry
        break;
    }
  }

  void _showSnack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: Colors.red.shade900),
    );
  }

  // ── UI ───────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    if (!_locked) return widget.child;

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? Colors.black : Colors.white;
    final textColor = isDark ? Colors.white : Colors.black;

    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 40),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // FORGE logo / icon
                Container(
                  width: 80,
                  height: 80,
                  decoration: BoxDecoration(
                    color: textColor.withValues(alpha: 0.08),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.shield_rounded,
                    size: 44,
                    color: textColor,
                  ),
                ),
                const SizedBox(height: 28),
                Text(
                  'FORGE',
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 6,
                    color: textColor,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Protected by biometric lock',
                  style: TextStyle(
                    fontSize: 14,
                    color: textColor.withValues(alpha: 0.5),
                    letterSpacing: 0.3,
                  ),
                ),
                const SizedBox(height: 56),

                // Fingerprint / retry button
                GestureDetector(
                  onTap: _authenticating ? null : _authenticate,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      color: textColor.withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: textColor.withValues(alpha: 0.2),
                        width: 1.5,
                      ),
                    ),
                    child: _authenticating
                        ? Padding(
                            padding: const EdgeInsets.all(20),
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: textColor,
                            ),
                          )
                        : Icon(
                            Icons.fingerprint_rounded,
                            size: 36,
                            color: textColor,
                          ),
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  _authenticating ? 'Verifying…' : 'Tap to authenticate',
                  style: TextStyle(
                    fontSize: 13,
                    color: textColor.withValues(alpha: 0.5),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
