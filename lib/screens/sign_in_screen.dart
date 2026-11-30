import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../main.dart';
import '../theme.dart';
import '../widgets.dart';

String? validateEmail(String? v) {
  final value = v?.trim() ?? '';
  if (value.isEmpty) return 'Enter your email';
  if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(value)) {
    return 'Enter a valid email, like name@mail.com';
  }
  return null;
}

String? validatePassword(String? v) {
  if (v == null || v.isEmpty) return 'Enter your password';
  if (v.length < 6) return 'Password needs at least 6 characters';
  return null;
}

/// "Continue with Google", drawn to Google's sign-in branding rules:
/// the full-colour G, neutral fill, #747775 outline (light) / #8E918F (dark).
class GoogleButton extends StatelessWidget {
  const GoogleButton({super.key, required this.onPressed});
  final Future<void> Function() onPressed;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final fg = dark ? const Color(0xFFE3E3E3) : const Color(0xFF1F1F1F);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF131314) : Colors.white,
        borderRadius: BorderRadius.circular(AppTheme.rControl),
        border: Border.all(
          color: dark ? const Color(0xFF8E918F) : const Color(0xFF747775),
        ),
      ),
      child: LoadingButton(
        kind: ButtonKind.plain,
        color: fg,
        onPressed: onPressed,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Image.asset(
              'assets/images/google_g.png',
              width: 20,
              height: 20,
              excludeFromSemantics: true,
            ),
            const SizedBox(width: 12),
            Flexible(
              child: Text(
                'Continue with Google',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontWeight: FontWeight.w500, color: fg),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class OrDivider extends StatelessWidget {
  const OrDivider({super.key, this.label = 'or'});
  final String label;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 20),
    child: Row(
      children: [
        const Expanded(child: Divider()),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(label, style: Theme.of(context).textTheme.bodySmall),
        ),
        const Expanded(child: Divider()),
      ],
    ),
  );
}

/// Shared by sign in and sign up. On success the AuthGate at the root shows the
/// right home screen, so we only need to close any pages on top of it.
Future<void> continueWithGoogle(BuildContext context) async {
  final state = context.read<AppState>();
  final error = await state.signInWithGoogle();
  if (!context.mounted) return;
  if (error != null) return showMessage(context, error, error: true);
  HapticFeedback.lightImpact();
  Navigator.popUntil(context, (r) => r.isFirst);
}

class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key});

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _hidePassword = true;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _fillDemo(String email) {
    _email.text = email;
    _password.text = '123456';
    HapticFeedback.selectionClick();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    final error = await context.read<AppState>().signIn(
      _email.text,
      _password.text,
    );
    if (!mounted) return;
    if (error != null) return showMessage(context, error, error: true);
    HapticFeedback.lightImpact(); // AuthGate switches to the home screen
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
              child: Form(
                key: _form,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Center(child: Logomark(size: 84)),
                    const SizedBox(height: 20),
                    Text(
                      'Med-Care',
                      style: t.displaySmall,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Book a clinic visit in under a minute, without a phone call',
                      style: t.bodyLarge?.copyWith(color: cs.onSurfaceVariant),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 40),
                    GoogleButton(onPressed: () => continueWithGoogle(context)),
                    const OrDivider(label: 'or use your email'),
                    TextFormField(
                      controller: _email,
                      decoration: const InputDecoration(
                        hintText: 'Email',
                        prefixIcon: Icon(CupertinoIcons.envelope),
                      ),
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      autofillHints: const [AutofillHints.email],
                      autocorrect: false,
                      validator: validateEmail,
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: _password,
                      obscureText: _hidePassword,
                      decoration: InputDecoration(
                        hintText: 'Password',
                        prefixIcon: const Icon(CupertinoIcons.lock),
                        suffixIcon: IconButton(
                          tooltip: _hidePassword
                              ? 'Show password'
                              : 'Hide password',
                          icon: Icon(
                            _hidePassword
                                ? CupertinoIcons.eye_slash
                                : CupertinoIcons.eye,
                            size: 20,
                          ),
                          onPressed: () =>
                              setState(() => _hidePassword = !_hidePassword),
                        ),
                      ),
                      textInputAction: TextInputAction.done,
                      autofillHints: const [AutofillHints.password],
                      onFieldSubmitted: (_) => _submit(),
                      validator: validatePassword,
                    ),
                    const SizedBox(height: 16),
                    LoadingButton(
                      onPressed: _submit,
                      child: const Text('Sign In'),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          'New to Med-Care?',
                          style: t.bodyLarge?.copyWith(
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                        TextButton(
                          onPressed: () =>
                              Navigator.pushNamed(context, Routes.signUp),
                          child: const Text('Create Account'),
                        ),
                      ],
                    ),
                    if (context.read<AppState>().isDemo) ...[
                      const SizedBox(height: 8),
                      Wrap(
                        alignment: WrapAlignment.center,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text('Demo accounts:', style: t.bodySmall),
                          TextButton(
                            onPressed: () => _fillDemo('laith@medcare.jo'),
                            child: const Text('Patient'),
                          ),
                          TextButton(
                            onPressed: () => _fillDemo('staff@medcare.jo'),
                            child: const Text('Staff'),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
