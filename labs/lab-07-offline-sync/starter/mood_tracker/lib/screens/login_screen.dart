import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../models/api_exceptions.dart';
import '../state/session_notifier.dart';

/// Returns an error message, or `null` when [email] looks usable.
///
/// The server checks the address properly; this only catches typos early.
String? validateEmail(String? email) {
  final value = email?.trim() ?? '';
  if (value.isEmpty) return 'Enter your email';
  if (!value.contains('@')) return 'Enter a valid email address';
  return null;
}

/// Returns an error message, or `null` when [username] is 3 to 100
/// characters long, as the server requires.
String? validateUsername(String? username) {
  final length = username?.trim().length ?? 0;
  if (length < 3 || length > 100) return 'Use 3 to 100 characters';
  return null;
}

/// Returns an error message, or `null` when [password] is acceptable.
///
/// A new password must have at least 6 characters and at most 72 bytes in
/// UTF-8, the limit of the server's password hashing: `a` takes 1 byte, `ą`
/// takes 2, an emoji 4. A password for logging in only must not be empty.
String? validatePassword(String? password, {required bool isNew}) {
  final value = password ?? '';
  if (value.isEmpty) return 'Enter your password';
  if (!isNew) return null;
  if (value.length < 6) return 'Use at least 6 characters';
  if (utf8.encode(value).length > 72) {
    return 'Too long: at most 72 bytes (letters such as ą count twice)';
  }
  return null;
}

/// Logs in, or creates an account and then logs in, on the course backend.
///
/// After a successful login the session holds the access token and the
/// user's ID, and the router leaves this screen by itself. The fields start
/// empty: a demo account is never filled in by the app.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();

  /// Creating an account instead of logging in.
  bool _registering = false;

  /// A request is on its way; the buttons are disabled until it ends.
  bool _busy = false;

  /// Why the last attempt failed, shown under the fields.
  String? _error;

  @override
  void dispose() {
    _emailController.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });

    final session = ref.read(sessionProvider.notifier);
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    String? error;
    try {
      if (_registering) {
        await session.register(
          email: email,
          username: _usernameController.text.trim(),
          password: password,
        );
      } else {
        await session.logIn(email: email, password: password);
      }
    } on Exception catch (failure) {
      error = describeFailure(failure);
    } finally {
      // finally runs even when something unexpected is thrown, so the button
      // is never left disabled. While we waited, a successful login may have
      // made the router replace this screen: a State that is no longer
      // mounted must not call setState.
      if (mounted) {
        setState(() {
          _busy = false;
          _error = error;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // Why the app sent the user here, for example an expired session.
    final message = ref.watch(sessionProvider).message;

    return Scaffold(
      appBar: AppBar(
        title: Text(_registering ? 'Create an account' : 'Log in'),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (message != null) ...[
                        Card(
                          color: theme.colorScheme.secondaryContainer,
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Text(message),
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],
                      Text(
                        'Your entries are saved on this device. Sign in to '
                        'sync them with the course server.',
                        style: theme.textTheme.bodyLarge,
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _emailController,
                        decoration: const InputDecoration(
                          labelText: 'Email',
                          border: OutlineInputBorder(),
                        ),
                        keyboardType: TextInputType.emailAddress,
                        autofillHints: const [AutofillHints.email],
                        validator: validateEmail,
                      ),
                      if (_registering) ...[
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _usernameController,
                          decoration: const InputDecoration(
                            labelText: 'Username',
                            border: OutlineInputBorder(),
                          ),
                          validator: validateUsername,
                        ),
                      ],
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _passwordController,
                        decoration: const InputDecoration(
                          labelText: 'Password',
                          border: OutlineInputBorder(),
                        ),
                        obscureText: true,
                        autofillHints: const [AutofillHints.password],
                        validator: (value) =>
                            validatePassword(value, isNew: _registering),
                      ),
                      if (_error != null) ...[
                        const SizedBox(height: 12),
                        Text(
                          _error!,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.error,
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: _busy ? null : _submit,
                        child: Text(
                          _busy
                              ? 'Please wait…'
                              : _registering
                              ? 'Create account'
                              : 'Log in',
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: _busy
                            ? null
                            : () => setState(() {
                                _registering = !_registering;
                                _error = null;
                              }),
                        child: Text(
                          _registering
                              ? 'I have an account: log in'
                              : 'No account yet? Create one',
                        ),
                      ),
                    ],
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
