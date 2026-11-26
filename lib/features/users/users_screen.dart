import 'package:material_ui/material_ui.dart';

import '../../core/network/api_client.dart';
import '../../core/network/workspace_api.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/section_card.dart';

class UsersScreen extends StatefulWidget {
  const UsersScreen({
    super.key,
    required this.token,
    required this.email,
    required this.organizationId,
    required this.role,
  });
  final String token, email, role;
  final int organizationId;
  @override
  State<UsersScreen> createState() => _UsersScreenState();
}

class _UsersScreenState extends State<UsersScreen> {
  final _api = WorkspaceApi(ApiClient());
  late Future<List<Map<String, dynamic>>> _members;
  bool get _canInvite => widget.role == 'owner' || widget.role == 'manager';
  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() => _members = _api.members(
    widget.token,
    widget.email,
    widget.organizationId,
  );

  Future<void> _invite() async {
    final email = TextEditingController();
    var role = 'staff';
    final form = GlobalKey<FormState>();
    final result = await showDialog<(String, String)?>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, update) => AlertDialog(
          title: const Text('Invite team member'),
          content: Form(
            key: form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: email,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(labelText: 'Gmail address'),
                  validator: (value) =>
                      value == null ||
                          !RegExp(
                            r'^[^@\s]+@gmail\.com$',
                            caseSensitive: false,
                          ).hasMatch(value.trim())
                      ? 'Enter a Gmail address.'
                      : null,
                ),
                DropdownButtonFormField<String>(
                  initialValue: role,
                  decoration: const InputDecoration(labelText: 'Role'),
                  items: const [
                    DropdownMenuItem(value: 'staff', child: Text('Staff')),
                    DropdownMenuItem(value: 'manager', child: Text('Manager')),
                  ],
                  onChanged: (value) {
                    if (value != null) update(() => role = value);
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                if (form.currentState!.validate()) {
                  Navigator.pop(context, (email.text, role));
                }
              },
              child: const Text('Send invitation'),
            ),
          ],
        ),
      ),
    );
    email.dispose();
    if (result == null || !mounted) return;
    try {
      await _api.invite(
        widget.token,
        widget.email,
        widget.organizationId,
        result.$1,
        result.$2,
      );
      if (mounted) {
        setState(_load);
        _notice('Invitation sent.');
      }
    } on ApiException catch (error) {
      if (mounted) _notice(error.message, error: true);
    }
  }

  void _notice(String text, {bool error = false}) =>
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(text),
          backgroundColor: error ? AppColors.danger : AppColors.success,
        ),
      );

  @override
  Widget build(
    BuildContext context,
  ) => FutureBuilder<List<Map<String, dynamic>>>(
    future: _members,
    builder: (context, snapshot) => RefreshIndicator(
      onRefresh: () async => setState(_load),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Users',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Organization members and invitations',
                      style: TextStyle(color: AppColors.muted, fontSize: 12),
                    ),
                  ],
                ),
              ),
              if (_canInvite)
                IconButton.filled(
                  onPressed: _invite,
                  tooltip: 'Invite user',
                  icon: const Icon(Icons.person_add_alt_1),
                ),
            ],
          ),
          const SizedBox(height: 14),
          if (snapshot.hasError)
            SectionCard(
              child: Column(
                children: [
                  Text(
                    snapshot.error.toString(),
                    style: const TextStyle(color: AppColors.danger),
                  ),
                  TextButton(
                    onPressed: () => setState(_load),
                    child: const Text('Retry'),
                  ),
                ],
              ),
            ),
          if (snapshot.connectionState == ConnectionState.waiting)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator()),
            ),
          if (snapshot.hasData && snapshot.data!.isEmpty)
            const SectionCard(
              child: Text(
                'No members found.',
                style: TextStyle(color: AppColors.muted),
              ),
            ),
          for (final member in snapshot.data ?? const <Map<String, dynamic>>[])
            Padding(
              padding: const EdgeInsets.only(bottom: 9),
              child: SectionCard(
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 19,
                      backgroundColor: AppColors.accentSoft,
                      child: Text(
                        (member['full_name']?.toString().isNotEmpty ?? false)
                            ? member['full_name'].toString()[0].toUpperCase()
                            : '?',
                        style: const TextStyle(
                          color: AppColors.accent,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            member['full_name']?.toString() ?? 'Member',
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            member['email']?.toString() ?? '',
                            style: const TextStyle(
                              color: AppColors.muted,
                              fontSize: 10,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          member['role']?.toString() ?? '',
                          style: const TextStyle(
                            color: AppColors.accent,
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          member['status']?.toString() ?? '',
                          style: const TextStyle(
                            color: AppColors.muted,
                            fontSize: 10,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    ),
  );
}
