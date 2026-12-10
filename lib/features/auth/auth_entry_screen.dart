import 'package:material_ui/material_ui.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../core/network/api_client.dart';
import '../../core/widgets/brand_mark.dart';
import 'auth_service.dart';
import 'login_screen.dart';

class AuthEntryScreen extends StatelessWidget {
  const AuthEntryScreen({
    super.key,
    required this.authService,
    required this.onSignedIn,
  });
  final AuthService authService;
  final Future<void> Function(AuthResult) onSignedIn;

  @override
  Widget build(BuildContext context) =>
      CreateAccountScreen(authService: authService, onSignedIn: onSignedIn);
}

class CreateAccountScreen extends StatefulWidget {
  const CreateAccountScreen({
    super.key,
    required this.authService,
    required this.onSignedIn,
  });
  final AuthService authService;
  final Future<void> Function(AuthResult) onSignedIn;
  @override
  State<CreateAccountScreen> createState() => _CreateAccountScreenState();
}

class _CreateAccountScreenState extends State<CreateAccountScreen> {
  final _form = GlobalKey<FormState>();
  final _first = TextEditingController();
  final _last = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirmPassword = TextEditingController();
  final _code = TextEditingController();
  bool _verification = false;
  bool _busy = false;
  bool _passwordVisible = false;
  bool _confirmPasswordVisible = false;
  final _googleSignIn = GoogleSignIn.instance;
  late final String _googleNonce = AuthService.createGoogleNonce();
  String? _googleCredential;
  bool _googleReady = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _initGoogle();
  }

  Future<void> _initGoogle() async {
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
            _error =
                'Google sign-up is not configured for this device. Check the mobile OAuth client IDs.';
          }
        });
      }
    } catch (_) {
      if (mounted)
        setState(
          () => _error = 'Google sign-in is not configured for this device.',
        );
    }
  }

  Future<void> _signUpWithGoogle() async {
    if (_busy || !_googleReady) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final account = await _googleSignIn.authenticate();
      final credential = account.authentication.idToken;
      if (credential == null || credential.isEmpty) {
        throw const ApiException('Google did not return an ID token.');
      }
      final result = await widget.authService.googleLoginOrRegistrationRequired(
        credential,
        _googleNonce,
      );
      if (!mounted) return;
      if (result == null) {
        setState(() {
          _googleCredential = credential;
          _busy = false;
        });
      } else {
        setState(() {
          _error =
              'A StockWise account already uses this Gmail. Sign in instead.';
          _busy = false;
        });
      }
    } catch (e) {
      if (mounted)
        setState(() {
          _error = e.toString();
          _busy = false;
        });
    }
  }

  @override
  void dispose() {
    _first.dispose();
    _last.dispose();
    _email.dispose();
    _password.dispose();
    _confirmPassword.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (_googleCredential != null) {
        final result = await widget.authService.finishGoogleRegistration(
          idToken: _googleCredential!,
          nonce: _googleNonce,
          password: _password.text,
        );
        if (mounted) await widget.onSignedIn(result);
      } else if (_verification) {
        final result = await widget.authService.verifyRegistration(
          _email.text,
          _code.text,
        );
        if (!mounted) return;
        if (result.requiresTwoFactor) {
          Navigator.of(context).pushReplacement(
            MaterialPageRoute<void>(
              builder: (_) => LoginScreen(
                authService: widget.authService,
                onSignedIn: widget.onSignedIn,
              ),
            ),
          );
        } else {
          await widget.onSignedIn(result);
        }
      } else {
        await widget.authService.register(
          name: '${_first.text.trim()} ${_last.text.trim()}',
          email: _email.text,
          password: _password.text,
        );
        if (mounted) setState(() => _verification = true);
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _field(
    String label,
    TextEditingController controller, {
    bool obscureText = false,
    VoidCallback? onToggleVisibility,
    String? Function(String?)? validator,
    TextInputType? keyboardType,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextFormField(
      controller: controller,
      enabled: !_busy && (!_verification || controller == _email),
      obscureText: obscureText,
      keyboardType: keyboardType,
      validator: validator,
      style: const TextStyle(color: Colors.white, fontSize: 14),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: Colors.white),
        filled: true,
        fillColor: Colors.white.withValues(alpha: .04),
        enabledBorder: const OutlineInputBorder(
          borderSide: BorderSide(color: Colors.white54),
          borderRadius: BorderRadius.zero,
        ),
        focusedBorder: const OutlineInputBorder(
          borderSide: BorderSide(color: Colors.white),
          borderRadius: BorderRadius.zero,
        ),
        errorBorder: const OutlineInputBorder(
          borderSide: BorderSide(color: Colors.redAccent),
          borderRadius: BorderRadius.zero,
        ),
        focusedErrorBorder: const OutlineInputBorder(
          borderSide: BorderSide(color: Colors.redAccent),
          borderRadius: BorderRadius.zero,
        ),
        suffixIcon: onToggleVisibility == null
            ? null
            : IconButton(
                tooltip: obscureText ? 'Show password' : 'Hide password',
                onPressed: _busy ? null : onToggleVisibility,
                icon: Icon(
                  obscureText ? Icons.visibility : Icons.visibility_off,
                  color: Colors.white70,
                ),
              ),
      ),
    ),
  );

  Widget _registerCard() => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Card(
          color: const Color(0x553C4140),
          shape: const RoundedRectangleBorder(
            side: BorderSide(color: Color(0x55FFFFFF)),
            borderRadius: BorderRadius.zero,
          ),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Form(
              key: _form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_googleCredential != null) ...[
                    const Text(
                      'Finish Google registration',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 21,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Create a password for your StockWise account.',
                      style: TextStyle(color: Colors.white70, fontSize: 13),
                    ),
                    const SizedBox(height: 18),
                    _field(
                      'Password',
                      _password,
                      obscureText: !_passwordVisible,
                      onToggleVisibility: () =>
                          setState(() => _passwordVisible = !_passwordVisible),
                      validator: (v) =>
                          v == null ||
                              v.length < 8 ||
                              !RegExp(r'[A-Z]').hasMatch(v) ||
                              !RegExp(r'[^A-Za-z0-9]').hasMatch(v)
                          ? 'Use 8+ characters, an uppercase letter and a special character.'
                          : null,
                    ),
                    _field(
                      'Confirm password',
                      _confirmPassword,
                      obscureText: !_confirmPasswordVisible,
                      onToggleVisibility: () => setState(
                        () =>
                            _confirmPasswordVisible = !_confirmPasswordVisible,
                      ),
                      validator: (v) => v != _password.text
                          ? 'Passwords do not match.'
                          : null,
                    ),
                  ] else if (_verification) ...[
                    const Text(
                      'Verify your Gmail',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 21,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Enter the 8-digit code sent to ${_email.text}.',
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 20),
                    _field(
                      'Gmail verification code',
                      _code,
                      keyboardType: TextInputType.number,
                      validator: (v) =>
                          v == null || !RegExp(r'^\d{8}$').hasMatch(v)
                          ? 'Enter the 8-digit code.'
                          : null,
                    ),
                  ] else ...[
                    const Text(
                      'Create your StockWise account',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 5),
                    const Text(
                      'Enter your details to create your account.',
                      style: TextStyle(color: Colors.white70, fontSize: 13),
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Expanded(
                          child: _field(
                            'First name',
                            _first,
                            validator: (v) => v == null || v.trim().isEmpty
                                ? 'Enter your first name.'
                                : null,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _field(
                            'Last name',
                            _last,
                            validator: (v) => v == null || v.trim().isEmpty
                                ? 'Enter your last name.'
                                : null,
                          ),
                        ),
                      ],
                    ),
                    _field(
                      'Email',
                      _email,
                      keyboardType: TextInputType.emailAddress,
                      validator: (v) =>
                          v == null ||
                              !RegExp(r'^[^@]+@(gmail\.com|googlemail\.com)$')
                                  .hasMatch(v)
                          ? 'Use a Gmail address.'
                          : null,
                    ),
                    _field(
                      'Password',
                      _password,
                      obscureText: !_passwordVisible,
                      onToggleVisibility: () =>
                          setState(() => _passwordVisible = !_passwordVisible),
                      validator: (v) =>
                          v == null ||
                              v.length < 8 ||
                              !RegExp(r'[A-Z]').hasMatch(v) ||
                              !RegExp(r'[^A-Za-z0-9]').hasMatch(v)
                          ? 'Use 8+ characters, an uppercase letter and a special character.'
                          : null,
                    ),
                    const Padding(
                      padding: EdgeInsets.only(top: 0, bottom: 10),
                      child: Text(
                        'Use 8 to 128 characters, including a capital letter and a special character.',
                        style: TextStyle(color: Colors.white70, fontSize: 11),
                      ),
                    ),
                    _field(
                      'Confirm password',
                      _confirmPassword,
                      obscureText: !_confirmPasswordVisible,
                      onToggleVisibility: () => setState(
                        () =>
                            _confirmPasswordVisible = !_confirmPasswordVisible,
                      ),
                      validator: (v) => v != _password.text
                          ? 'Passwords do not match.'
                          : null,
                    ),
                  ],
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Text(
                        _error!,
                        style: const TextStyle(color: Colors.redAccent),
                      ),
                    ),
                  const SizedBox(height: 4),
                  FilledButton(
                    onPressed: _busy ? null : _submit,
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.black,
                      shape: const RoundedRectangleBorder(),
                      minimumSize: const Size.fromHeight(42),
                    ),
                    child: Text(
                      _busy
                          ? 'Please wait…'
                          : _googleCredential != null
                          ? 'Create StockWise account'
                          : _verification
                          ? 'Verify Gmail and create account'
                          : 'Create account',
                    ),
                  ),
                  if (_verification)
                    TextButton(
                      onPressed: _busy
                          ? null
                          : () async {
                              try {
                                await widget.authService.resendRegistrationCode(
                                  _email.text,
                                );
                                if (mounted)
                                  setState(
                                    () => _error =
                                        'A new verification code was sent.',
                                  );
                              } catch (e) {
                                if (mounted)
                                  setState(() => _error = e.toString());
                              }
                            },
                      child: const Text('Resend verification code'),
                    ),
                  if (_googleCredential == null) ...[
                    const SizedBox(height: 14),
                    const Row(
                      children: [
                        Expanded(child: Divider(color: Colors.white70)),
                        Padding(
                          padding: EdgeInsets.symmetric(horizontal: 10),
                          child: Text(
                            'or',
                            style: TextStyle(color: Colors.white70, fontSize: 12),
                          ),
                        ),
                        Expanded(child: Divider(color: Colors.white70)),
                      ],
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: _busy || !_googleReady
                          ? null
                          : _signUpWithGoogle,
                      icon: const Text(
                        'G',
                        style: TextStyle(
                          color: Color(0xFF4285F4),
                          fontWeight: FontWeight.bold,
                          fontSize: 18,
                        ),
                      ),
                      label: const Text('Sign up with Google'),
                      style: OutlinedButton.styleFrom(
                        backgroundColor: const Color(0xFFF5F5F5),
                        foregroundColor: const Color(0xFF202124),
                        minimumSize: const Size.fromHeight(40),
                        shape: const RoundedRectangleBorder(),
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  Center(
                    child: TextButton(
                      onPressed: () => Navigator.of(context).pushReplacement(
                        MaterialPageRoute<void>(
                          builder: (_) => LoginScreen(
                            authService: widget.authService,
                            onSignedIn: (_) async {},
                          ),
                        ),
                      ),
                      child: const Text('Already have an account? Sign in'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );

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
            if (!wide) return _registerCard();
            return Row(
              children: [
                Expanded(flex: 53, child: _registerCard()),
                Expanded(
                  flex: 47,
                  child: Container(
                    color: const Color(0xFF050A12),
                    padding: const EdgeInsets.symmetric(horizontal: 48),
                    child: const Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        BrandMark(),
                        SizedBox(height: 48),
                        Text(
                          'GET STARTED WITH STOCKWISE',
                          style: TextStyle(
                            color: Color(0xFFE07A2E),
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1,
                          ),
                        ),
                        SizedBox(height: 16),
                        Text(
                          'Build a clearer picture of your stock.',
                          textAlign: TextAlign.right,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 30,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        SizedBox(height: 14),
                        Text(
                          'Create an account to set up your organization or join one by invitation. Keep your products, stock status, and team access together.',
                          textAlign: TextAlign.right,
                          style: TextStyle(
                            color: Color(0xFFB8C3CE),
                            height: 1.6,
                          ),
                        ),
                        SizedBox(height: 32),
                        _RegisterFeature(
                          'Set up products and categories in one catalog',
                        ),
                        _RegisterFeature(
                          'Bring in existing products with CSV import',
                        ),
                        _RegisterFeature('Spot low-stock items sooner'),
                        _RegisterFeature(
                          'Invite teammates as managers or staff',
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    ),
  );
}

class _RegisterFeature extends StatelessWidget {
  const _RegisterFeature(this.text);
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
