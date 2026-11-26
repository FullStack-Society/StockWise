import 'package:material_ui/material_ui.dart';

import '../../core/network/api_client.dart';
import '../../core/network/workspace_api.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/section_card.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, required this.token});
  final String token;
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _api = WorkspaceApi(ApiClient());
  final _name = TextEditingController();
  final _reorderPoint = TextEditingController();
  late Future<List<Map<String, dynamic>>> _settings;
  String _timezone = 'Asia/Manila';
  bool _initialized = false;
  bool _saving = false;
  @override
  void initState() {
    super.initState();
    _settings = Future.wait([
      _api.settings(widget.token),
      _api.inventoryDefaults(widget.token),
    ]);
    _settings.then((values) {
      if (!mounted || _initialized) return;
      final profile = values[0];
      _name.text = profile['name']?.toString() ?? '';
      _timezone = profile['timezone']?.toString() ?? 'Asia/Manila';
      _reorderPoint.text =
          values[1]['default_reorder_point']?.toString() ?? '50';
      setState(() => _initialized = true);
    });
  }

  @override
  void dispose() {
    _name.dispose();
    _reorderPoint.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final parsed = int.tryParse(_reorderPoint.text);
    if (_name.text.trim().isEmpty || parsed == null || parsed < 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Enter a name and a non-negative reorder point.'),
          backgroundColor: AppColors.danger,
        ),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      await Future.wait([
        _api.updateProfile(widget.token, _name.text, _timezone),
        _api.updateInventoryDefaults(widget.token, parsed),
      ]);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Settings saved.'),
            backgroundColor: AppColors.success,
          ),
        );
      }
    } on ApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error.message),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(
    BuildContext context,
  ) => FutureBuilder<List<Map<String, dynamic>>>(
    future: _settings,
    builder: (context, snapshot) => ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Settings', style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 4),
        const Text(
          'Profile and inventory defaults',
          style: TextStyle(color: AppColors.muted, fontSize: 12),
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
                  onPressed: () => setState(() {
                    _initialized = false;
                    _settings = Future.wait([
                      _api.settings(widget.token),
                      _api.inventoryDefaults(widget.token),
                    ]);
                  }),
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
        if (!snapshot.hasData && !snapshot.hasError)
          const Padding(
            padding: EdgeInsets.all(32),
            child: Center(child: CircularProgressIndicator()),
          ),
        if (snapshot.hasData) ...[
          SectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SectionHeading('Account profile'),
                const SizedBox(height: 10),
                Text(
                  'Email',
                  style: const TextStyle(color: AppColors.muted, fontSize: 11),
                ),
                const SizedBox(height: 4),
                Text(
                  snapshot.data![0]['email']?.toString() ?? '',
                  style: const TextStyle(fontSize: 13),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _name,
                  decoration: const InputDecoration(labelText: 'Display name'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: _timezone,
                  decoration: const InputDecoration(labelText: 'Timezone'),
                  items: const [
                    DropdownMenuItem(
                      value: 'Asia/Manila',
                      child: Text('Asia/Manila'),
                    ),
                    DropdownMenuItem(
                      value: 'Asia/Singapore',
                      child: Text('Asia/Singapore'),
                    ),
                    DropdownMenuItem(
                      value: 'America/Los_Angeles',
                      child: Text('America/Los_Angeles'),
                    ),
                    DropdownMenuItem(
                      value: 'America/Chicago',
                      child: Text('America/Chicago'),
                    ),
                    DropdownMenuItem(
                      value: 'America/New_York',
                      child: Text('America/New_York'),
                    ),
                    DropdownMenuItem(
                      value: 'Europe/London',
                      child: Text('Europe/London'),
                    ),
                    DropdownMenuItem(
                      value: 'Europe/Berlin',
                      child: Text('Europe/Berlin'),
                    ),
                    DropdownMenuItem(value: 'UTC', child: Text('UTC')),
                  ],
                  onChanged: (value) {
                    if (value != null) setState(() => _timezone = value);
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SectionHeading('Inventory defaults'),
                const SizedBox(height: 10),
                TextField(
                  controller: _reorderPoint,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Default reorder point',
                    helperText: 'Used when new inventory items are added.',
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: _saving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Save settings'),
          ),
        ],
      ],
    ),
  );
}
