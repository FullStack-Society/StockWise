import 'package:material_ui/material_ui.dart';

import '../core/models/organization.dart';
import '../core/network/api_client.dart';
import '../core/network/session_store.dart';
import '../core/theme/app_theme.dart';
import '../features/auth/auth_service.dart';
import '../features/auth/organization_screen.dart';
import '../features/auth/login_screen.dart';
import '../features/shell/app_shell.dart';

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});
  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  final _store = const SessionStore();
  final _api = ApiClient();
  late final _auth = AuthService(_api, _store);
  bool _loading = true;
  bool _rememberSession = false;
  String? _token;
  String? _email;
  String? _name;
  String? _error;
  List<Organization> _organizations = const [];
  Organization? _organization;

  @override
  void initState() {
    super.initState();
    _restore();
  }

  Future<void> _restore() async {
    final token = await _store.readToken();
    final email = await _store.readEmail();
    final name = await _store.readName();
    if (token == null || email == null) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    setState(() {
      _rememberSession = true;
      _token = token;
      _email = email;
      _name = name;
    });
    await _loadOrganizations(restoring: true);
  }

  Future<void> _onSignedIn(AuthResult result) async {
    final token = result.token;
    final email = result.email;
    if (token == null || email == null) {
      throw const ApiException('The sign-in response is incomplete.');
    }
    final name = result.name ?? 'StockWise user';
    await _store.saveSession(
      token: token,
      email: email,
      name: name,
      rememberMe: result.rememberMe,
    );
    if (!mounted) return;
    setState(() {
      _rememberSession = result.rememberMe;
      _token = token;
      _email = email;
      _name = name;
      _loading = true;
      _error = null;
    });
    await _loadOrganizations();
  }

  Future<void> _loadOrganizations({bool restoring = false}) async {
    try {
      final token = _token!;
      final email = _email!;
      final organizations = await _auth.organizations(token, email);
      final savedId = int.tryParse(await _store.readOrganizationId() ?? '');
      Organization? selected;
      for (final organization in organizations) {
        if (organization.id == savedId) selected = organization;
      }
      selected ??= organizations.length == 1 ? organizations.first : null;
      if (selected != null && _rememberSession) {
        await _store.saveOrganizationId(selected.id);
      }
      if (mounted) {
        setState(() {
          _organizations = organizations;
          _organization = selected;
          _error = null;
          _loading = false;
        });
      }
    } on ApiException catch (error) {
      if (error.statusCode == 401 || error.statusCode == 403) {
        await _store.clearSession();
        if (mounted) {
          setState(() {
            _rememberSession = false;
            _token = null;
            _email = null;
            _name = null;
            _organization = null;
            _loading = false;
            _error = null;
          });
        }
      } else if (mounted) {
        setState(() {
          _error = error.message;
          _loading = false;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = error.toString();
          _loading = false;
        });
      }
    }
    if (restoring && mounted && _token == null) {
      setState(() => _loading = false);
    }
  }

  Future<void> _selectOrganization(Organization organization) async {
    if (_rememberSession) await _store.saveOrganizationId(organization.id);
    if (mounted) {
      setState(() {
        _organization = organization;
        _organizations = [
          ..._organizations.where((item) => item.id != organization.id),
          organization,
        ];
      });
    }
  }

  Future<void> _refreshOrganizations() async {
    try {
      final organizations = await _auth.organizations(_token!, _email!);
      if (mounted) setState(() => _organizations = organizations);
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    }
  }

  Future<void> _workspaceChanged() async {
    if (_rememberSession) await _store.saveOrganizationId(-1);
    if (!mounted) return;
    await _loadOrganizations();
  }

  Future<void> _signOut() async {
    await _store.clearSession();
    if (mounted) {
      setState(() {
        _rememberSession = false;
        _token = null;
        _email = null;
        _name = null;
        _organization = null;
        _organizations = const [];
        _error = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_error != null) {
      return Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.cloud_off_outlined,
                  size: 38,
                  color: AppColors.accent,
                ),
                const SizedBox(height: 12),
                const Text('Could not connect to StockWise'),
                const SizedBox(height: 8),
                Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppColors.muted, fontSize: 12),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () {
                    setState(() {
                      _loading = true;
                      _error = null;
                    });
                    _loadOrganizations();
                  },
                  child: const Text('Retry connection'),
                ),
                if (_token == null)
                  TextButton(
                    onPressed: _signOut,
                    child: const Text('Back to sign in'),
                  ),
              ],
            ),
          ),
        ),
      );
    }
    if (_token == null) {
      return LoginScreen(authService: _auth, onSignedIn: _onSignedIn);
    }
    if (_organization == null) {
      return OrganizationScreen(
        authService: _auth,
        token: _token!,
        email: _email!,
        organizations: _organizations,
        onSelected: _selectOrganization,
        onSignOut: _signOut,
      );
    }
    return AppShell(
      token: _token!,
      email: _email!,
      name: _name ?? 'StockWise user',
      organization: _organization!,
      onSignOut: _signOut,
      onSelectOrganization: _organizations.length > 1
          ? () => setState(() => _organization = null)
          : null,
      onUnauthorized: _signOut,
      onRefreshOrganizations: _refreshOrganizations,
      onWorkspaceChanged: _workspaceChanged,
    );
  }
}
