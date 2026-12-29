// F8 family: docs/families/F8.md
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import '../../services/firebase/firebase_auth_guard.dart';

import '../../core/theme/app_theme.dart';

Future<bool> showVerifiedEmailIdentityDialog(BuildContext context) async {
  if (Firebase.apps.isEmpty) {
    return false;
  }
  return await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (_) => const _VerifiedEmailIdentityDialog(),
      ) ??
      false;
}

class _VerifiedEmailIdentityDialog extends StatefulWidget {
  const _VerifiedEmailIdentityDialog();

  @override
  State<_VerifiedEmailIdentityDialog> createState() =>
      _VerifiedEmailIdentityDialogState();
}

class _VerifiedEmailIdentityDialogState
    extends State<_VerifiedEmailIdentityDialog> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _createAccount = false;
  bool _obscurePassword = true;
  String? _infoMessage;
  bool _awaitingVerification = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    if (!email.contains('@') || password.isEmpty) {
      setState(() => _error = 'Enter a valid email address and password.');
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final credential = _createAccount
          ? await FirebaseAuthGuard.createOrLinkEmailAccount(
              email: email,
              password: password,
            )
          : await FirebaseAuthGuard.signInWithEmail(
              email: email,
              password: password,
            );
      final user = credential.user;
      if (user == null) {
        setState(
          () => _error = 'Firebase did not return an authenticated user.',
        );
        return;
      }
      if (user.emailVerified) {
        if (mounted) Navigator.of(context).pop(true);
        return;
      }
      await FirebaseAuthGuard.sendEmailVerification();
      if (mounted) setState(() => _awaitingVerification = true);
    } on FirebaseAuthException catch (error) {
      if (!mounted) return;
      final message = switch (error.code) {
        'email-already-in-use' || 'credential-already-in-use' => 'This email already belongs to an account. Sign in to that account; existing local data will not be merged automatically.',
        'invalid-credential' ||
        'wrong-password' ||
        'user-not-found' => 'The email or password is not correct.',
        'weak-password' => 'Choose a stronger password.',
        'operation-not-allowed' =>
          'Email/password sign-in is not enabled for this Firebase project.',
        'network-request-failed' =>
          'Could not reach Firebase. Check your connection and try again.',
        _ => 'Email authentication failed. Please try again.',
      };
      setState(() => _error = message);
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _checkVerification() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final verified =
          await FirebaseAuthGuard.reloadAndCheckEmailVerification();
      if (!mounted) return;
      if (verified) {
        Navigator.of(context).pop(true);
      } else {
        setState(
          () => _error = 'Email verification is not confirmed yet. Open the verification message, then try again.',
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not refresh verification status.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resendVerification() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await FirebaseAuthGuard.sendEmailVerification();
      if (mounted) {
        setState(
          () =>
              _infoMessage = 'A new verification link was sent to your inbox.',
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not resend the verification message.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _sendPasswordReset() async {
    final email = _emailController.text.trim();
    if (!email.contains('@')) {
      setState(() => _error = 'Enter your email address first.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await FirebaseAuthGuard.sendPasswordResetEmail(email);
      if (mounted) {
        setState(
          () => _error =
              'If the account exists, a password reset email was sent.',
        );
      }
    } on FirebaseAuthException {
      if (mounted) {
        setState(
          () => _error =
              'Could not send a password reset email. Try again later.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final awaitingVerification = _awaitingVerification;
    return AlertDialog(
      scrollable: true,
      title: Text(
        awaitingVerification
            ? 'Verify your email'
            : _createAccount
            ? 'Connect a verified email'
            : 'Sign in with email',
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              awaitingVerification
                  ? 'A verification message was sent to ${_emailController.text.trim()}. Local/offline access remains available. Cloud access is not enabled until verification succeeds.'
                  : 'Use a verified email identity for secure cloud access. PIN-based local/offline access remains available.',
              style: const TextStyle(fontSize: 13),
            ),
            if (!awaitingVerification) ...[
              const SizedBox(height: 14),
              TextField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                decoration: const InputDecoration(
                  labelText: 'Email address',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _passwordController,
                obscureText: _obscurePassword,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _busy ? null : _submit(),
                autofillHints: [
                  _createAccount
                      ? AutofillHints.newPassword
                      : AutofillHints.password,
                ],
                decoration: InputDecoration(
                  labelText: 'Password',
                  border: const OutlineInputBorder(),
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscurePassword
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                    ),
                    onPressed: () =>
                        setState(() => _obscurePassword = !_obscurePassword),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: _busy
                    ? null
                    : () => setState(() {
                        _createAccount = !_createAccount;
                        _error = null;
                      }),
                child: Text(
                  _createAccount
                      ? 'Already have an account? Sign in'
                      : 'Need an account? Create one',
                ),
              ),
              if (!_createAccount)
                TextButton(
                  onPressed: _busy ? null : _sendPasswordReset,
                  child: const Text('Forgot password?'),
                ),
            ],
            if (_infoMessage != null) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: TmgColors.activeSurface,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: TmgColors.activeSurface),
                ),
                child: Text(
                  _infoMessage!,
                  style: TextStyle(color: TmgColors.positive, fontSize: 13),
                ),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(false),
          child: const Text('Continue offline'),
        ),
        if (awaitingVerification) ...[
          TextButton(
            onPressed: _busy ? null : _resendVerification,
            child: const Text('Resend verification'),
          ),
          FilledButton(
            onPressed: _busy ? null : _checkVerification,
            child: Text(_busy ? 'Checking…' : 'I verified my email'),
          ),
        ] else
          FilledButton(
            onPressed: _busy ? null : _submit,
            child: Text(
              _busy
                  ? 'Please wait…'
                  : _createAccount
                  ? 'Create account'
                  : 'Sign in',
            ),
          ),
      ],
    );
  }
}
