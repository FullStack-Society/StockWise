import 'package:material_ui/material_ui.dart';

import '../../core/network/api_client.dart';
import 'auth_service.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key, required this.authService});
  final AuthService authService;
  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _email = TextEditingController();
  final _resetLink = TextEditingController();
  final _password = TextEditingController();
  final _confirmPassword = TextEditingController();
  bool _busy = false;
  bool _resetMode = false;
  bool _passwordVisible = false;
  bool _confirmPasswordVisible = false;
  String? _message;
  String? _error;
  @override
  void dispose() {
    _email.dispose();
    _resetLink.dispose();
    _password.dispose();
    _confirmPassword.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_resetMode) {
      await _submitNewPassword();
      return;
    }
    final email = _email.text.trim();
    if (!RegExp(r'^[^@]+@[^@]+\.[^@]+$').hasMatch(email)) {
      setState(() {
        _error = 'Enter a valid email address.';
        _message = null;
      });
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _message = null;
    });
    try {
      await widget.authService.forgotPassword(email);
      if (mounted)
        setState(() {
          _busy = false;
          _message = 'If an account matches that email, a reset link was sent. '
              'Check your inbox and spam folder, then paste the full link here '
              'to set a new password.';
        });
    } catch (e) {
      if (mounted)
        setState(() {
          _busy = false;
          _error = e.toString();
        });
    }
  }

  Future<void> _submitNewPassword() async {
    final linkOrToken = _resetLink.text.trim();
    final token =
        Uri.tryParse(linkOrToken)?.queryParameters['token'] ?? linkOrToken;
    final password = _password.text;
    if (token.length < 32 || token.length > 256) {
      setState(() {
        _error = 'Paste a valid password reset link or token.';
        _message = null;
      });
      return;
    }
    if (password.length < 12 ||
        password.length > 128 ||
        !RegExp(r'[A-Z]').hasMatch(password) ||
        !RegExp(r'[^A-Za-z0-9]').hasMatch(password)) {
      setState(() {
        _error = 'Use 12–128 characters, including one capital letter and one special character.';
        _message = null;
      });
      return;
    }
    if (password != _confirmPassword.text) {
      setState(() {
        _error = 'The passwords do not match.';
        _message = null;
      });
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _message = null;
    });
    try {
      await widget.authService.resetPassword(token, password);
      if (mounted) {
        setState(() {
          _busy = false;
          _message = 'Your password has been updated. You can sign in now.';
        });
      }
    } on ApiException catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = error.message;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = error.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(_resetMode ? 'Set new password' : 'Reset password'),
    ),
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  _resetMode ? 'Create a new password' : 'Forgot password?',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 8),
                Text(
                  _resetMode
                      ? 'The reset link works in both the desktop and mobile applications. Paste the full link or just its token here, then choose a new password.'
                      : 'Enter the email on your account and we’ll send a reset link.',
                ),
                const SizedBox(height: 24),
                if (!_resetMode)
                  TextField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'Email address',
                      prefixIcon: Icon(Icons.mail_outline),
                    ),
                  )
                else ...[
                  TextField(
                    controller: _resetLink,
                    decoration: const InputDecoration(
                      labelText: 'Reset link or token',
                      prefixIcon: Icon(Icons.link),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _password,
                    obscureText: !_passwordVisible,
                    decoration: InputDecoration(
                      labelText: 'New password',
                      helperText: '12–128 characters, including a capital and special character.',
                      suffixIcon: IconButton(
                        tooltip: _passwordVisible
                            ? 'Hide password'
                            : 'Show password',
                        onPressed: () => setState(
                          () => _passwordVisible = !_passwordVisible,
                        ),
                        icon: Icon(
                          _passwordVisible
                              ? Icons.visibility_off
                              : Icons.visibility,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _confirmPassword,
                    obscureText: !_confirmPasswordVisible,
                    decoration: InputDecoration(
                      labelText: 'Confirm new password',
                      suffixIcon: IconButton(
                        tooltip: _confirmPasswordVisible
                            ? 'Hide password'
                            : 'Show password',
                        onPressed: () => setState(
                          () => _confirmPasswordVisible =
                              !_confirmPasswordVisible,
                        ),
                        icon: Icon(
                          _confirmPasswordVisible
                              ? Icons.visibility_off
                              : Icons.visibility,
                        ),
                      ),
                    ),
                  ),
                ],
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(
                      _error!,
                      style: const TextStyle(color: Colors.red),
                    ),
                  ),
                if (_message != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(_message!),
                  ),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: _busy ? null : _submit,
                  child: Text(
                    _busy
                        ? (_resetMode ? 'Updating…' : 'Sending…')
                        : (_resetMode ? 'Set new password' : 'Send reset link'),
                  ),
                ),
                TextButton(
                  onPressed: _busy
                      ? null
                      : () => setState(() {
                          _resetMode = !_resetMode;
                          _error = null;
                          _message = null;
                        }),
                  child: Text(
                    _resetMode
                        ? 'Request a new reset link'
                        : 'I already have a reset link',
                  ),
                ),
                if (_resetMode && _message != null)
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Back to sign in'),
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
