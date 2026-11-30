import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/supabase/supabase_config.dart';
import '../../core/theme/forge_theme.dart';
import '../../providers/auth_provider.dart';

class ResetPasswordScreen extends ConsumerStatefulWidget {
  const ResetPasswordScreen({super.key});

  @override
  ConsumerState<ResetPasswordScreen> createState() =>
      _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends ConsumerState<ResetPasswordScreen> {
  final _password = TextEditingController();
  final _confirmPassword = TextEditingController();
  final _form = GlobalKey<FormState>();
  bool _loading = false;
  bool _updated = false;
  String? _error;

  // OTP verification state
  bool _otpVerified = false;
  bool _otpVerifying = false;
  bool _otpAttempted = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_otpAttempted) {
      _otpAttempted = true;
      _verifyOtpIfNeeded();
    }
  }

  Future<void> _verifyOtpIfNeeded() async {
    final uri = GoRouterState.of(context).uri;
    final tokenHash = uri.queryParameters['token_hash'];
    final type = uri.queryParameters['type'];

    if (type == 'recovery' && tokenHash != null && tokenHash.isNotEmpty) {
      setState(() {
        _otpVerifying = true;
        _error = null;
      });
      try {
        await SupabaseConfig.client.auth.verifyOTP(
          tokenHash: tokenHash,
          type: OtpType.recovery,
        );
        if (mounted) setState(() => _otpVerified = true);
      } catch (e) {
        if (mounted) {
          setState(() =>
              _error = e.toString().replaceAll('Exception: ', ''));
        }
      } finally {
        if (mounted) setState(() => _otpVerifying = false);
      }
    } else {
      // No OTP params — allow form to show (session-based flow)
      setState(() => _otpVerified = true);
    }
  }

  @override
  void dispose() {
    _password.dispose();
    _confirmPassword.dispose();
    super.dispose();
  }

  Future<void> _updatePassword() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await ref
          .read(authServiceProvider)
          .updatePassword(_password.text);
      if (mounted) setState(() => _updated = true);
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString().replaceAll('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ForgeTheme.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: const BackButton(color: ForgeTheme.textPrimary),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Container(
                padding: const EdgeInsets.all(26),
                decoration: BoxDecoration(
                  color: ForgeTheme.surfaceWhite,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: ForgeTheme.border, width: 0.8),
                ),
                child: _otpVerifying
                    ? const Center(
                        child: Padding(
                          padding: EdgeInsets.symmetric(vertical: 32),
                          child: CircularProgressIndicator(),
                        ),
                      )
                    : _updated
                        ? _buildSuccess()
                        : _buildForm(),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildForm() {
    return Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Choose a new password',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          const Text(
            'Use at least 12 characters.',
            style: TextStyle(fontSize: 13, color: ForgeTheme.textSecondary),
          ),
          const SizedBox(height: 20),
          if (_error != null) ...[
            Text(_error!, style: const TextStyle(color: Color(0xFFFF6B6B))),
            const SizedBox(height: 14),
          ],
          TextFormField(
            controller: _password,
            obscureText: true,
            decoration: const InputDecoration(labelText: 'New password'),
            validator: (value) => value == null || value.length < 12
                ? 'Use at least 12 characters.'
                : null,
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _confirmPassword,
            obscureText: true,
            decoration: const InputDecoration(labelText: 'Confirm password'),
            validator: (value) => value != _password.text
                ? 'Passwords do not match.'
                : null,
          ),
          const SizedBox(height: 22),
          ElevatedButton(
            onPressed: (_loading || !_otpVerified) ? null : _updatePassword,
            style: ElevatedButton.styleFrom(
              backgroundColor: ForgeTheme.slateDark,
              foregroundColor: Colors.white,
              minimumSize: const Size(double.infinity, 48),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
            ),
            child: _loading
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Text(
                    'Update Password',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildSuccess() {
    return Column(
      children: [
        const Icon(
          Icons.check_circle_outline,
          color: Colors.white,
          size: 54,
        ),
        const SizedBox(height: 16),
        const Text(
          'Password updated',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        const Text(
          'Your FORGE password has been changed.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13, color: ForgeTheme.textSecondary),
        ),
        const SizedBox(height: 24),
        ElevatedButton(
          onPressed: () => context.go('/feed'),
          style: ElevatedButton.styleFrom(
            backgroundColor: ForgeTheme.slateDark,
            foregroundColor: Colors.white,
            minimumSize: const Size(double.infinity, 48),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),
          ),
          child: const Text('Continue to FORGE'),
        ),
      ],
    );
  }
}
