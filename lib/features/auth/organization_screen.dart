import 'package:material_ui/material_ui.dart';

import '../../core/models/organization.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/brand_mark.dart';
import 'auth_service.dart';
import '../settings/settings_screen.dart';

class OrganizationScreen extends StatefulWidget {
  const OrganizationScreen({
    super.key,
    required this.authService,
    required this.token,
    required this.email,
    required this.organizations,
    required this.onSelected,
    required this.onSignOut,
  });
  final AuthService authService;
  final String token;
  final String email;
  final List<Organization> organizations;
  final ValueChanged<Organization> onSelected;
  final VoidCallback onSignOut;

  @override
  State<OrganizationScreen> createState() => _OrganizationScreenState();
}

class _OrganizationScreenState extends State<OrganizationScreen> {
  final _name = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    if (_name.text.trim().isEmpty) {
      setState(() => _error = 'Enter an organization name.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final org = await widget.authService.createOrganization(
        widget.token,
        widget.email,
        _name.text,
      );
      if (mounted) {
        widget.onSelected(org);
      }
    } on ApiException catch (error) {
      if (mounted) {
        setState(() {
          _error = error.message;
          _busy = false;
        });
      }
    }
  }

  void _openAccountSettings() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SettingsScreen(
          token: widget.token,
          onAccountDeleted: () {
            Navigator.of(context).pop();
            widget.onSignOut();
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const BrandMark(),
                const SizedBox(height: 32),
                Text(
                  widget.organizations.isEmpty
                      ? 'Create your workspace'
                      : 'Choose a workspace',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 7),
                Text(
                  widget.organizations.isEmpty
                      ? 'Set up an organization to load your StockWise inventory.'
                      : 'Select the organization you want to work in.',
                  style: const TextStyle(color: AppColors.muted, fontSize: 13),
                ),
                const SizedBox(height: 20),
                if (widget.organizations.isNotEmpty)
                  ...widget.organizations.map(
                    (org) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: () => widget.onSelected(org),
                          icon: const Icon(Icons.storefront_outlined),
                          label: Text('${org.name}  ·  ${org.role}'),
                        ),
                      ),
                    ),
                  )
                else
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text(
                            'Organization name',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextField(
                            controller: _name,
                            textCapitalization: TextCapitalization.words,
                            decoration: const InputDecoration(
                              hintText: 'My business',
                              prefixIcon: Icon(Icons.storefront_outlined),
                            ),
                          ),
                          if (_error != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 12),
                              child: Text(
                                _error!,
                                style: const TextStyle(
                                  color: AppColors.danger,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          const SizedBox(height: 18),
                          FilledButton(
                            onPressed: _busy ? null : _create,
                            child: _busy
                                ? const CircularProgressIndicator(
                                    strokeWidth: 2,
                                  )
                                : const Text('Create organization'),
                          ),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: 14),
                if (widget.organizations.isEmpty)
                  OutlinedButton.icon(
                    onPressed: _busy ? null : _openAccountSettings,
                    icon: const Icon(Icons.settings_outlined),
                    label: const Text('Account settings'),
                  ),
                TextButton(
                  onPressed: widget.onSignOut,
                  child: const Text('Sign out'),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
