import 'package:material_ui/material_ui.dart';

import '../../core/network/api_client.dart';
import '../../core/network/apis/organizations_api.dart';
import '../../core/theme/app_theme.dart';
import 'users_page.dart';

class UsersScreen extends StatefulWidget {
  const UsersScreen({
    super.key,
    required this.token,
    required this.email,
    required this.organizationId,
    required this.role,
    required this.organizationName,
    required this.onWorkspaceChanged,
  });
  final String token, email, role;
  final String organizationName;
  final VoidCallback onWorkspaceChanged;
  final int organizationId;
  @override
  State<UsersScreen> createState() => _UsersScreenState();
}

class _UsersScreenState extends State<UsersScreen> {
  final _api = OrganizationsApi(ApiClient());
  late Future<List<Map<String, dynamic>>> _members;
  bool get _canInvite => widget.role == 'owner' || widget.role == 'manager';
  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() => _members = widget.role == 'staff'
      ? Future.value(const <Map<String, dynamic>>[])
      : _api.members(widget.token, widget.email, widget.organizationId);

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
                  decoration: const InputDecoration(labelText: 'Email address'),
                  validator: (value) =>
                      value == null ||
                          !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                              .hasMatch(value.trim())
                      ? 'Enter a valid email address.'
                      : null,
                ),
                DropdownButtonFormField<String>(
                  initialValue: role,
                  decoration: const InputDecoration(labelText: 'Role'),
                  items: [
                    const DropdownMenuItem(
                      value: 'staff',
                      child: Text('Staff'),
                    ),
                    if (widget.role == 'owner')
                      const DropdownMenuItem(
                        value: 'manager',
                        child: Text('Manager'),
                      ),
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

  Future<void> _remove(Map<String, dynamic> member) async {
    final memberEmail = member['email']?.toString() ?? '';
    if (memberEmail.isEmpty) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove team member?'),
        content: Text('Remove $memberEmail from this organization?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await _api.removeMember(
        widget.token,
        widget.email,
        widget.organizationId,
        memberEmail,
      );
      if (mounted) {
        setState(_load);
        _notice('Member removed.');
      }
    } on ApiException catch (e) {
      if (mounted) _notice(e.message, error: true);
    }
  }

  Future<void> _changeRole(Map<String, dynamic> member, String role) async {
    final memberEmail = member['email']?.toString() ?? '';
    if (memberEmail.isEmpty || widget.role != 'owner') return;
    try {
      await _api.changeMemberRole(
        widget.token,
        widget.email,
        widget.organizationId,
        memberEmail,
        role,
      );
      if (mounted) {
        setState(_load);
        _notice('Member role updated.');
      }
    } on ApiException catch (error) {
      if (mounted) _notice(error.message, error: true);
    }
  }

  bool _canRemove(Map<String, dynamic> member) {
    if (member['email']?.toString() == widget.email) return false;
    final targetRole = member['role']?.toString();
    if (widget.role == 'owner') return targetRole != 'owner';
    return widget.role == 'manager' && targetRole == 'staff';
  }

  Future<void> _leave() async {
    if (widget.role == 'owner') {
      _notice(
        'Transfer ownership before leaving this organization.',
        error: true,
      );
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Leave organization?'),
        content: Text(
          'Leave ${widget.organizationName}? You will lose access to its inventory.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Leave'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await _api.leaveOrganization(
        widget.token,
        widget.organizationId,
        widget.email,
      );
      widget.onWorkspaceChanged();
    } on ApiException catch (error) {
      if (mounted) _notice(error.message, error: true);
    }
  }

  Future<void> _renameOrganization() async {
    final name = TextEditingController(text: widget.organizationName);
    final updated = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Rename organization'),
        content: TextField(
          controller: name,
          decoration: const InputDecoration(labelText: 'Organization name'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, name.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    name.dispose();
    if (updated == null || updated.isEmpty || !mounted) return;
    try {
      await _api.updateOrganization(
        widget.token,
        widget.organizationId,
        widget.email,
        updated,
      );
      widget.onWorkspaceChanged();
    } on ApiException catch (error) {
      if (mounted) _notice(error.message, error: true);
    }
  }

  Future<void> _transferOwnership() async {
    final email = TextEditingController();
    final target = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Transfer ownership'),
        content: TextField(
          controller: email,
          keyboardType: TextInputType.emailAddress,
          decoration: const InputDecoration(labelText: 'Current member email'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, email.text.trim()),
            child: const Text('Transfer'),
          ),
        ],
      ),
    );
    email.dispose();
    if (target == null || target.isEmpty || !mounted) return;
    try {
      await _api.transferOwnership(
        widget.token,
        widget.organizationId,
        widget.email,
        target,
      );
      widget.onWorkspaceChanged();
    } on ApiException catch (error) {
      if (mounted) _notice(error.message, error: true);
    }
  }

  Future<void> _deleteOrganization() async {
    final confirmation = TextEditingController();
    final phrase = 'DELETE ${widget.organizationName}';
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete organization?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'This permanently removes ${widget.organizationName} and its access. Type "$phrase" to confirm.',
            ),
            TextField(controller: confirmation),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(context, confirmation.text == phrase),
            child: const Text('Delete organization'),
          ),
        ],
      ),
    );
    confirmation.dispose();
    if (ok != true || !mounted) return;
    try {
      await _api.deleteOrganization(
        widget.token,
        widget.organizationId,
        widget.email,
      );
      widget.onWorkspaceChanged();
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
  Widget build(BuildContext context) => UsersPage(
    members: _members,
    role: widget.role,
    email: widget.email,
    canInvite: _canInvite,
    onRefresh: () async => setState(_load),
    onRenameOrganization: _renameOrganization,
    onTransferOwnership: _transferOwnership,
    onDeleteOrganization: _deleteOrganization,
    onInvite: _invite,
    onLeave: _leave,
    onChangeRole: _changeRole,
    canRemove: _canRemove,
    onRemove: _remove,
  );
}
