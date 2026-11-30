import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/theme/forge_theme.dart';
import '../../providers/auth_provider.dart';

class SignUpScreen extends ConsumerStatefulWidget {
  const SignUpScreen({super.key});

  @override
  ConsumerState<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends ConsumerState<SignUpScreen> {
  final _username = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _form = GlobalKey<FormState>();
  bool _loading = false;
  bool _obscure = true;
  bool _termsAccepted = false;
  String? _error;

  @override
  void dispose() {
    _username.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _signUp() async {
    if (!_form.currentState!.validate()) return;
    if (!_termsAccepted) {
      setState(() => _error = 'You must agree to the Terms of Service & EULA to continue.');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await ref
          .read(authServiceProvider)
          .signUp(
            email: _email.text.trim(),
            password: _password.text,
            username: _username.text.trim(),
          );
      if (mounted) context.go('/feed');
    } catch (_) {
      setState(
        () => _error =
            ref.read(authStateProvider).error ??
            'Could not create your account. Please try again.',
      );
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
        child: LayoutBuilder(
          builder: (context, viewport) {
            final horizontalPadding = viewport.maxWidth < 360 ? 12.0 : 24.0;
            final availableWidth = viewport.maxWidth - horizontalPadding * 2;
            final contentWidth = availableWidth < 420 ? availableWidth : 420.0;
            final compact = viewport.maxWidth < 360;
            return SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: EdgeInsets.symmetric(
                horizontal: horizontalPadding,
                vertical: 10,
              ),
              child: Center(
                child: SizedBox(
                  width: contentWidth,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      // ── Brand Header ───────────────────────────────
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          'BROTHERHOOD',
                          style: ForgeTheme.brandFont(
                            fontSize: compact ? 28 : 32,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 2.0,
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'THE BROTHERHOOD NETWORK',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.5,
                          color: ForgeTheme.textMuted,
                        ),
                      ),

                      const SizedBox(height: 28),

                      // ── Form Card ──────────────────────────────────
                      Container(
                        padding: EdgeInsets.all(compact ? 16 : 26),
                        decoration: BoxDecoration(
                          color: ForgeTheme.surfaceWhite,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(
                            color: ForgeTheme.border,
                            width: 0.8,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.04),
                              blurRadius: 16,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Form(
                          key: _form,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Create your account',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                  color: ForgeTheme.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 4),
                              const Text(
                                'Step into high accountability and mentorship.',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: ForgeTheme.textSecondary,
                                ),
                              ),

                              const SizedBox(height: 20),

                              if (_error != null) ...[
                                Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF1A1A1A),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: Colors.white12,
                                    ),
                                  ),
                                  child: Wrap(
                                    spacing: 8,
                                    runSpacing: 6,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      const Icon(
                                        Icons.error_outline,
                                        color: Colors.white,
                                        size: 18,
                                      ),
                                      Text(
                                        _error!,
                                        softWrap: true,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 16),
                              ],

                              // Username Field
                              TextFormField(
                                controller: _username,
                                autocorrect: false,
                                style: const TextStyle(
                                  color: ForgeTheme.textPrimary,
                                  fontSize: 14,
                                ),
                                decoration: const InputDecoration(
                                  labelText: 'Username',
                                  prefixIcon: Icon(
                                    Icons.person_outline,
                                    size: 20,
                                  ),
                                ),
                                validator: (v) =>
                                    v == null || v.trim().length < 3
                                    ? 'Enter a username (min 3 chars)'
                                    : null,
                              ),

                              const SizedBox(height: 14),

                              // Email Field
                              TextFormField(
                                controller: _email,
                                keyboardType: TextInputType.emailAddress,
                                autocorrect: false,
                                style: const TextStyle(
                                  color: ForgeTheme.textPrimary,
                                  fontSize: 14,
                                ),
                                decoration: const InputDecoration(
                                  labelText: 'Email',
                                  prefixIcon: Icon(
                                    Icons.mail_outline,
                                    size: 20,
                                  ),
                                ),
                                validator: (v) => v == null || !v.contains('@')
                                    ? 'Enter a valid email'
                                    : null,
                              ),

                              const SizedBox(height: 14),

                              // Password Field
                              TextFormField(
                                controller: _password,
                                obscureText: _obscure,
                                style: const TextStyle(
                                  color: ForgeTheme.textPrimary,
                                  fontSize: 14,
                                ),
                                decoration: InputDecoration(
                                  labelText: 'Password',
                                  prefixIcon: const Icon(
                                    Icons.lock_outline,
                                    size: 20,
                                  ),
                                  suffixIcon: IconButton(
                                    icon: Icon(
                                      _obscure
                                          ? Icons.visibility_outlined
                                          : Icons.visibility_off_outlined,
                                      size: 20,
                                    ),
                                    onPressed: () =>
                                        setState(() => _obscure = !_obscure),
                                  ),
                                ),
                                validator: (v) => v == null || v.length < 4
                                    ? 'Password must be at least 4 characters'
                                    : null,
                              ),

                               const SizedBox(height: 14),

                              // Terms & EULA Agreement Checkbox
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  SizedBox(
                                    width: 24,
                                    height: 24,
                                    child: Checkbox(
                                      value: _termsAccepted,
                                      activeColor: Colors.white,
                                      checkColor: Colors.white,
                                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                      onChanged: (val) => setState(() => _termsAccepted = val ?? false),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: GestureDetector(
                                      onTap: () => setState(() => _termsAccepted = !_termsAccepted),
                                      child: Wrap(
                                        crossAxisAlignment: WrapCrossAlignment.center,
                                        children: [
                                          const Text(
                                            'I agree to the ',
                                            style: TextStyle(
                                              color: ForgeTheme.textSecondary,
                                              fontSize: 12,
                                            ),
                                          ),
                                          GestureDetector(
                                            onTap: () => _showTermsDialog(context),
                                            child: const Text(
                                              'Terms of Service & EULA',
                                              style: TextStyle(
                                                color: Colors.white,
                                                fontSize: 12,
                                                fontWeight: FontWeight.w700,
                                                decoration: TextDecoration.underline,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),

                              const SizedBox(height: 20),

                              // Submit Button
                              ElevatedButton(
                                onPressed: _loading ? null : _signUp,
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
                                        'Create Account',
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                              ),

                              const SizedBox(height: 16),
                            ],
                          ),
                        ),
                      ),

                      const SizedBox(height: 24),

                      // Bottom Sign In Link
                      Wrap(
                        alignment: WrapAlignment.center,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 4,
                        children: [
                          const Text(
                            'Already a brother? ',
                            style: TextStyle(
                              color: ForgeTheme.textSecondary,
                              fontSize: 13,
                            ),
                          ),
                          GestureDetector(
                            onTap: () => context.pop(),
                            child: const Text(
                              'Sign In',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  void _showTermsDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ForgeTheme.surface,
        title: const Text(
          'Terms of Service & EULA',
          style: TextStyle(
            color: ForgeTheme.textPrimary,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
        content: const SingleChildScrollView(
          child: Text(
            'FORGE is a community founded on mutual respect, honor, and accountability.\n\n'
            '1. Zero Tolerance for Harassment:\n'
            'Hate speech, abuse, harassment, defamation, or threatening behavior will result in an immediate and permanent ban.\n\n'
            '2. Privacy & Screenshot Protection:\n'
            'Content shared in the Anonymous Vault is confidential. Any attempt to record, scrape, or publish vault discussions outside FORGE violates these terms.\n\n'
            '3. User-Generated Content:\n'
            'You are responsible for all posts, audio notes, and media you submit. Content violating community guidelines will be removed promptly upon reporting.\n\n'
            '4. Termination of Accounts:\n'
            'You may request account deletion at any time in Settings. FORGE reserves the right to suspend or terminate accounts that breach this agreement.\n\n'
            'By continuing, you confirm that you are at least 17 years old and agree to uphold the Brotherhood Code of Conduct.',
            style: TextStyle(
              color: ForgeTheme.textSecondary,
              fontSize: 13,
              height: 1.45,
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () async {
              final uri = Uri.parse('https://forgebrotherhood.app/terms');
              if (await canLaunchUrl(uri)) launchUrl(uri, mode: LaunchMode.externalApplication);
            },
            child: const Text(
              'View Full Terms',
              style: TextStyle(color: ForgeTheme.textSecondary, fontSize: 12),
            ),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              setState(() => _termsAccepted = true);
            },
            child: const Text(
              'Accept & Continue',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}


