import 'package:material_ui/material_ui.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/brand_mark.dart';
import 'auth_service.dart';
import 'forgot_password_screen.dart';
import 'auth_entry_screen.dart' show CreateAccountScreen;

class LoginScreen extends StatefulWidget {
  const LoginScreen({
    super.key,
    required this.authService,
    required this.onSignedIn,
  });
  final AuthService authService;
  final Future<void> Function(AuthResult result) onSignedIn;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _code = TextEditingController();
  String? _challenge;
  String? _error;
  bool _busy = false;
  bool _passwordVisible = false;
  bool _rememberMe = false;
  final _googleSignIn = GoogleSignIn.instance;
  late final String _googleNonce = AuthService.createGoogleNonce();
  bool _googleReady = false;

  @override
  void initState() {
    super.initState();
    _initializeGoogleSignIn();
  }

  Future<void> _initializeGoogleSignIn() async {
    try {
      await _googleSignIn.initialize(
        clientId: googleIosClientId.isEmpty ? null : googleIosClientId,
        serverClientId: googleServerClientId.isEmpty
            ? null
            : googleServerClientId,
        nonce: _googleNonce,
      );
      if (mounted) {
        setState(() {
          _googleReady =
              googleServerClientId.isNotEmpty &&
              (Theme.of(context).platform != TargetPlatform.iOS ||
                  googleIosClientId.isNotEmpty);
          if (!_googleReady) {
            _error = 'Google sign-in needs the mobile OAuth client IDs. See the mobile README.';
          }
        });
      }
    } catch (_) {
      if (mounted) setState(() => _error = 'Google sign-in is not configured.');
    }
  }

  Future<void> _signInWithGoogle() async {
    if (!_googleReady || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final account = await _googleSignIn.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null || idToken.isEmpty) {
        throw const ApiException('Google did not return an ID token.');
      }
      final result = await widget.authService.loginWithGoogle(
        idToken,
        _googleNonce,
        rememberMe: _rememberMe,
      );
      if (!mounted) return;
      if (result.requiresTwoFactor) {
        setState(() {
          _challenge = result.challengeToken;
          _busy = false;
        });
      } else {
        await widget.onSignedIn(result);
      }
    } on ApiException catch (error) {
      if (mounted) {
        setState(() {
          _error = error.message;
          _busy = false;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = error.toString();
          _busy = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = _challenge == null
          ? await widget.authService.login(
              _email.text,
              _password.text,
              rememberMe: _rememberMe,
            )
          : await widget.authService.verifyTwoFactor(
              _challenge!,
              _code.text,
              rememberMe: _rememberMe,
            );
      if (!mounted) {
        return;
      }
      if (result.requiresTwoFactor) {
        setState(() {
          _challenge = result.challengeToken;
          _busy = false;
        });
      } else {
        await widget.onSignedIn(result);
      }
    } on ApiException catch (error) {
      if (mounted) {
        setState(() {
          _error = error.message;
          _busy = false;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = error.toString();
          _busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomRight,
          colors: [Color(0xFF315C65), Color(0xFF8B4A2B), Color(0xFF171315)],
        ),
      ),
      child: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 760;
            final loginCard = Center(
              child: SingleChildScrollView(
                padding: EdgeInsets.all(wide ? 48 : 20),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Card(
                    color: const Color(0x553C4140),
                    shape: const RoundedRectangleBorder(
                      side: BorderSide(color: Color(0x55FFFFFF)),
                      borderRadius: BorderRadius.zero,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(28),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (!wide) const Center(child: BrandMark()),
                          if (!wide) const SizedBox(height: 24),
                          Text(
                            _challenge == null ? 'Sign in' : 'Verify it’s you',
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _challenge == null
                                ? 'sign in to your StockWise account.'
                                : 'Enter your authenticator or recovery code.',
                            style: const TextStyle(
                              color: Color(0xFFCCCCCC),
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 18),
                          Form(
                            key: _formKey,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (_challenge == null) ...[
                                  const _FieldLabel('Email'),
                                  TextFormField(
                                    controller: _email,
                                    keyboardType: TextInputType.emailAddress,
                                    autocorrect: false,
                                    autofillHints: const [
                                      AutofillHints.username,
                                    ],
                                    decoration: const InputDecoration(
                                      hintText: 'email@gmail.com',
                                      prefixIcon: Icon(Icons.mail_outline),
                                    ),
                                    validator: (value) =>
                                        value == null || !value.contains('@')
                                        ? 'Enter a valid email address.'
                                        : null,
                                  ),
                                  const SizedBox(height: 16),
                                  const _FieldLabel('Password'),
                                  TextFormField(
                                    controller: _password,
                                    obscureText: !_passwordVisible,
                                    autofillHints: const [
                                      AutofillHints.password,
                                    ],
                                    decoration: InputDecoration(
                                      hintText: 'Your password',
                                      prefixIcon: Icon(Icons.lock_outline),
                                      suffixIcon: IconButton(
                                        tooltip: _passwordVisible
                                            ? 'Hide password'
                                            : 'Show password',
                                        onPressed: () => setState(
                                          () => _passwordVisible =
                                              !_passwordVisible,
                                        ),
                                        icon: Icon(
                                          _passwordVisible
                                              ? Icons.visibility_off
                                              : Icons.visibility,
                                        ),
                                      ),
                                    ),
                                    validator: (value) =>
                                        value == null || value.isEmpty
                                        ? 'Enter your password.'
                                        : null,
                                  ),
                                  Row(
                                    children: [
                                      Checkbox(
                                        value: _rememberMe,
                                        onChanged: _busy
                                            ? null
                                            : (value) => setState(
                                                () => _rememberMe =
                                                    value ?? false,
                                              ),
                                      ),
                                      const Expanded(
                                        child: Text(
                                          'Remember me\nStay signed in for 30 days',
                                          style: TextStyle(
                                            fontSize: 12,
                                            height: 1.5,
                                          ),
                                        ),
                                      ),
                                      TextButton(
                                        onPressed: _busy
                                            ? null
                                            : () => Navigator.of(context).push(
                                                MaterialPageRoute<void>(
                                                  builder: (_) =>
                                                      ForgotPasswordScreen(
                                                        authService:
                                                            widget.authService,
                                                      ),
                                                ),
                                              ),
                                        child: const Text(
                                          'Forgot password?',
                                          style: TextStyle(fontSize: 12),
                                        ),
                                      ),
                                    ],
                                  ),
                                ] else ...[
                                  const _FieldLabel('Verification code'),
                                  TextFormField(
                                    controller: _code,
                                    autofocus: true,
                                    keyboardType: TextInputType.number,
                                    decoration: const InputDecoration(
                                      hintText: '6 digit code',
                                      prefixIcon: Icon(
                                        Icons.verified_user_outlined,
                                      ),
                                    ),
                                    validator: (value) =>
                                        value == null || value.trim().length < 6
                                        ? 'Enter your verification code.'
                                        : null,
                                  ),
                                  Align(
                                    alignment: Alignment.centerLeft,
                                    child: TextButton(
                                      onPressed: () => setState(() {
                                        _challenge = null;
                                        _code.clear();
                                        _error = null;
                                      }),
                                      child: const Text('Back to sign in'),
                                    ),
                                  ),
                                ],
                                if (_error != null) ...[
                                  const SizedBox(height: 14),
                                  Text(
                                    _error!,
                                    style: const TextStyle(
                                      color: AppColors.danger,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 20),
                                FilledButton(
                                  onPressed: _busy ? null : _submit,
                                  style: FilledButton.styleFrom(
                                    backgroundColor: Colors.black,
                                    foregroundColor: Colors.white,
                                    shape: const RoundedRectangleBorder(),
                                    minimumSize: const Size.fromHeight(44),
                                  ),
                                  child: _busy
                                      ? const SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        )
                                      : Text(
                                          _challenge == null
                                              ? 'Sign in'
                                              : 'Verify and continue',
                                        ),
                                ),
                                if (_challenge == null) ...[
                                  const SizedBox(height: 14),
                                  Row(
                                    children: const [
                                      Expanded(
                                        child: Divider(color: Colors.white70),
                                      ),
                                      Padding(
                                        padding: EdgeInsets.symmetric(
                                          horizontal: 10,
                                        ),
                                        child: Text(
                                          'or',
                                          style: TextStyle(
                                            color: Colors.white70,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ),
                                      Expanded(
                                        child: Divider(color: Colors.white70),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  OutlinedButton.icon(
                                    onPressed: _busy || !_googleReady
                                        ? null
                                        : _signInWithGoogle,
                                    icon: const Text(
                                      'G',
                                      style: TextStyle(
                                        color: Color(0xFF4285F4),
                                        fontWeight: FontWeight.bold,
                                        fontSize: 18,
                                      ),
                                    ),
                                    label: const Text('Sign in with Google'),
                                    style: OutlinedButton.styleFrom(
                                      backgroundColor: const Color(0xFFF5F5F5),
                                      foregroundColor: const Color(0xFF202124),
                                      minimumSize: const Size.fromHeight(44),
                                      shape: const RoundedRectangleBorder(),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Center(
                                    child: TextButton(
                                      onPressed: _busy
                                          ? null
                                          : () => Navigator.of(context).push(
                                              MaterialPageRoute<void>(
                                                builder: (_) =>
                                                    CreateAccountScreen(
                                                      authService:
                                                          widget.authService,
                                                      onSignedIn:
                                                          widget.onSignedIn,
                                                    ),
                                              ),
                                            ),
                                      child: const Text(
                                        'New to StockWise?\nCreate an account',
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
            if (!wide) return loginCard;
            return Row(
              children: [
                Expanded(
                  flex: 53,
                  child: Container(
                    color: const Color(0xFF050A12),
                    padding: const EdgeInsets.symmetric(horizontal: 56),
                    child: const Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        BrandMark(),
                        SizedBox(height: 48),
                        Text(
                          'INVENTORY MANAGEMENT FOR RETAIL',
                          style: TextStyle(
                            color: Color(0xFFE07A2E),
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        SizedBox(height: 16),
                        Text(
                          'Know what’s in stock.\nPlan what’s next.',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 34,
                            height: 1.2,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        SizedBox(height: 16),
                        Text(
                          'Keep your product catalog, stock status, team access, and inventory reports together in one workspace.',
                          style: TextStyle(
                            color: Color(0xFFB8C3CE),
                            fontSize: 15,
                            height: 1.6,
                          ),
                        ),
                        SizedBox(height: 32),
                        _Feature(
                          'See in-stock, low-stock, and critical products',
                        ),
                        _Feature('Import a product catalog from CSV'),
                        _Feature(
                          'Review inventory value and recorded stock movement',
                        ),
                        _Feature('Manage team access with clear roles'),
                      ],
                    ),
                  ),
                ),
                Expanded(flex: 47, child: loginCard),
              ],
            );
          },
        ),
      ),
    ),
  );
}

class _Feature extends StatelessWidget {
  const _Feature(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(border: Border.all(color: Colors.white54)),
      child: Text(
        '☑  $text',
        style: const TextStyle(color: Colors.white, fontSize: 13),
      ),
    ),
  );
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.label);
  final String label;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 7),
    child: Text(
      label,
      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
    ),
  );
}
