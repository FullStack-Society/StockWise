import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/section_card.dart';

/// User and role management page layout.
class UsersPage extends StatelessWidget {
  const UsersPage({
    super.key,
    required this.members,
    required this.role,
    required this.email,
    required this.canInvite,
    required this.onRefresh,
    required this.onRenameOrganization,
    required this.onTransferOwnership,
    required this.onDeleteOrganization,
    required this.onInvite,
    required this.onLeave,
    required this.onChangeRole,
    required this.canRemove,
    required this.onRemove,
  });

  final Future<List<Map<String, dynamic>>> members;
  final String role;
  final String email;
  final bool canInvite;
  final Future<void> Function() onRefresh;
  final VoidCallback onRenameOrganization;
  final VoidCallback onTransferOwnership;
  final VoidCallback onDeleteOrganization;
  final VoidCallback onInvite;
  final VoidCallback onLeave;
  final void Function(Map<String, dynamic>, String) onChangeRole;
  final bool Function(Map<String, dynamic>) canRemove;
  final ValueChanged<Map<String, dynamic>> onRemove;
  @override
  Widget build(
    BuildContext context,
  ) => FutureBuilder<List<Map<String, dynamic>>>(
    future: members,
    builder: (context, snapshot) => RefreshIndicator(
      onRefresh: onRefresh,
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
              if (role == 'owner')
                PopupMenuButton<String>(
                  onSelected: (value) {
                    if (value == 'rename') onRenameOrganization();
                    if (value == 'transfer') onTransferOwnership();
                    if (value == 'delete') onDeleteOrganization();
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(
                      value: 'rename',
                      child: Text('Rename organization'),
                    ),
                    PopupMenuItem(
                      value: 'transfer',
                      child: Text('Transfer ownership'),
                    ),
                    PopupMenuItem(
                      value: 'delete',
                      child: Text('Delete organization'),
                    ),
                  ],
                ),
              if (canInvite && role != 'staff')
                IconButton.filled(
                  onPressed: onInvite,
                  tooltip: 'Invite user',
                  icon: const Icon(Icons.person_add_alt_1),
                ),
            ],
          ),
          const SizedBox(height: 14),
          if (role != 'staff' && snapshot.hasData) ...[
            _userStats(snapshot.data!),
            const SizedBox(height: 12),
          ],
          if (role == 'staff') ...[
            SectionCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SectionHeading('Roles & permissions'),
                  const SizedBox(height: 6),
                  const Text(
                    'Staff can manage inventory and stock. Reports, settings, and user administration are limited to managers and the owner.',
                    style: TextStyle(color: AppColors.muted, fontSize: 12),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Owner · full access',
                    style: TextStyle(fontSize: 12),
                  ),
                  const Text(
                    'Manager · manages staff and workspace settings',
                    style: TextStyle(fontSize: 12),
                  ),
                  const Text(
                    'Staff · manages stock',
                    style: TextStyle(fontSize: 12),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: onLeave,
              icon: const Icon(Icons.logout),
              label: const Text('Leave organization'),
            ),
          ],
          if (role != 'staff') ...[
            if (snapshot.hasError)
              SectionCard(
                child: Column(
                  children: [
                    Text(
                      snapshot.error.toString(),
                      style: const TextStyle(color: AppColors.danger),
                    ),
                    TextButton(
                      onPressed: onRefresh,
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
            for (final member
                in snapshot.data ?? const <Map<String, dynamic>>[])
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
                          if (role == 'owner' &&
                              member['email']?.toString() != email &&
                              member['role']?.toString() != 'owner')
                            DropdownButton<String>(
                              value: member['role']?.toString() == 'manager'
                                  ? 'manager'
                                  : 'staff',
                              underline: const SizedBox.shrink(),
                              items: const [
                                DropdownMenuItem(
                                  value: 'manager',
                                  child: Text('Manager'),
                                ),
                                DropdownMenuItem(
                                  value: 'staff',
                                  child: Text('Staff'),
                                ),
                              ],
                              onChanged: (value) {
                                if (value != null && value != member['role']) {
                                  onChangeRole(member, value);
                                }
                              },
                            )
                          else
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
                      if (canRemove(member))
                        IconButton(
                          onPressed: () => onRemove(member),
                          tooltip: 'Remove member',
                          icon: const Icon(Icons.person_remove_outlined),
                        ),
                    ],
                  ),
                ),
              ),
          ],
        ],
      ),
    ),
  );

  Widget _userStats(List<Map<String, dynamic>> members) {
    int countRole(String role) => members
        .where((member) => member['role']?.toString().toLowerCase() == role)
        .length;
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 8,
      crossAxisSpacing: 8,
      childAspectRatio: 2.55,
      children: [
        _UserMetric(
          label: 'Total users',
          value: '${members.length}',
          icon: Icons.groups_outlined,
        ),
        _UserMetric(
          label: 'Owner',
          value: '${countRole('owner')}',
          icon: Icons.workspace_premium_outlined,
        ),
        _UserMetric(
          label: 'Managers',
          value: '${countRole('manager')}',
          icon: Icons.manage_accounts_outlined,
        ),
        _UserMetric(
          label: 'Staff',
          value: '${countRole('staff')}',
          icon: Icons.badge_outlined,
        ),
      ],
    );
  }
}

class _UserMetric extends StatelessWidget {
  const _UserMetric({
    required this.label,
    required this.value,
    required this.icon,
  });
  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) => SectionCard(
    child: Row(
      children: [
        Icon(icon, size: 18, color: AppColors.accent),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: AppColors.muted, fontSize: 9),
              ),
              Text(
                value,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
