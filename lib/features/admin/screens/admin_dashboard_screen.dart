import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/firebase/firebase_configuration.dart';
import '../../../core/providers/seismic_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../features/dashboard/widgets/sensor_status_panel.dart';
import '../../../features/dashboard/widgets/solar_battery_panel.dart';
import '../../../models/announcement.dart';
import '../../../services/admin_auth_service.dart';
import '../../../services/announcement_service.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  final _announcementService = AnnouncementService();
  late final Stream<List<Announcement>>? _announcements;

  @override
  void initState() {
    super.initState();
    _announcements = FirebaseConfiguration.isConfigured
        ? _announcementService.watchAllAnnouncements()
        : null;
  }

  Future<void> _signOut() async {
    try {
      await AdminAuthService().signOut();
      if (mounted) Navigator.of(context).pop();
    } on FirebaseAuthException catch (error) {
      if (mounted) _showMessage(error.message ?? error.code);
    }
  }

  Future<void> _editAnnouncement([Announcement? announcement]) async {
    final draft = await showDialog<AnnouncementDraft>(
      context: context,
      builder: (_) => _AnnouncementEditorDialog(announcement: announcement),
    );
    if (draft == null) return;

    try {
      await _announcementService.save(draft, existing: announcement);
    } on FirebaseException catch (error) {
      if (mounted) {
        _showMessage('Could not save announcement: ${error.message}');
      }
    } on StateError catch (error) {
      if (mounted) _showMessage(error.message);
    }
  }

  Future<void> _deleteAnnouncement(Announcement announcement) async {
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete announcement?'),
        content: Text('“${announcement.title}” will be permanently deleted.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (shouldDelete != true) return;

    try {
      await _announcementService.delete(announcement.id);
    } on FirebaseException catch (error) {
      if (mounted) {
        _showMessage('Could not delete announcement: ${error.message}');
      }
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Admin dashboard'),
        actions: [
          IconButton(
            tooltip: 'Sign out',
            onPressed: _signOut,
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: FirebaseConfiguration.isConfigured
          ? _buildDashboard(context)
          : const Center(child: Text('Firebase is not configured.')),
      floatingActionButton: FirebaseConfiguration.isConfigured
          ? FloatingActionButton.extended(
              onPressed: _editAnnouncement,
              icon: const Icon(Icons.add),
              label: const Text('Announcement'),
            )
          : null,
    );
  }

  Widget _buildDashboard(BuildContext context) {
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          sliver: SliverList(
            delegate: SliverChildListDelegate([
              Text(
                'Live component status',
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 12),
              Consumer<SeismicProvider>(
                builder: (context, provider, child) {
                  final health = provider.currentHealth;
                  return Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          Icon(
                            health == null
                                ? Icons.cloud_off_outlined
                                : Icons.cloud_done_outlined,
                            color: health == null
                                ? AppColors.secondaryText
                                : AppColors.normalGreen,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              health == null
                                  ? 'Sensor stream is waiting for readings.'
                                  : 'Sensor stream is active.',
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 12),
              const SolarBatteryPanel(),
              const SizedBox(height: 12),
              const SensorStatusPanel(),
              const SizedBox(height: 24),
              Text(
                'Announcements',
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 12),
              _buildAnnouncementList(),
            ]),
          ),
        ),
      ],
    );
  }

  Widget _buildAnnouncementList() {
    return StreamBuilder<List<Announcement>>(
      stream: _announcements,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text('Could not load announcements: ${snapshot.error}'),
            ),
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final announcements = snapshot.data!;
        if (announcements.isEmpty) {
          return const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text('No announcements yet. Add one to get started.'),
            ),
          );
        }

        return Column(
          children: announcements
              .map(
                (announcement) => Card(
                  child: ListTile(
                    title: Text(announcement.title),
                    subtitle: Text(
                      '${announcement.published ? 'Public' : 'Draft'} · ${announcement.message}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    leading: Icon(
                      announcement.published
                          ? Icons.campaign_outlined
                          : Icons.edit_note_outlined,
                      color: announcement.published
                          ? AppColors.primaryBlue
                          : AppColors.secondaryText,
                    ),
                    trailing: Wrap(
                      spacing: 2,
                      children: [
                        IconButton(
                          tooltip: 'Edit',
                          onPressed: () => _editAnnouncement(announcement),
                          icon: const Icon(Icons.edit_outlined),
                        ),
                        IconButton(
                          tooltip: 'Delete',
                          onPressed: () => _deleteAnnouncement(announcement),
                          icon: const Icon(Icons.delete_outline),
                        ),
                      ],
                    ),
                  ),
                ),
              )
              .toList(),
        );
      },
    );
  }
}

class _AnnouncementEditorDialog extends StatefulWidget {
  final Announcement? announcement;

  const _AnnouncementEditorDialog({required this.announcement});

  @override
  State<_AnnouncementEditorDialog> createState() =>
      _AnnouncementEditorDialogState();
}

class _AnnouncementEditorDialogState extends State<_AnnouncementEditorDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _messageController;
  late bool _published;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(
      text: widget.announcement?.title ?? '',
    );
    _messageController = TextEditingController(
      text: widget.announcement?.message ?? '',
    );
    _published = widget.announcement?.published ?? true;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context).pop(
      AnnouncementDraft(
        title: _titleController.text,
        message: _messageController.text,
        published: _published,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        widget.announcement == null ? 'New announcement' : 'Edit announcement',
      ),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _titleController,
                maxLength: 120,
                decoration: const InputDecoration(labelText: 'Title'),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Enter a title.';
                  }
                  if (value.trim().length > 120) {
                    return 'Use 120 characters or fewer.';
                  }
                  return null;
                },
              ),
              TextFormField(
                controller: _messageController,
                minLines: 3,
                maxLines: 6,
                maxLength: 2000,
                decoration: const InputDecoration(labelText: 'Message'),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Enter a message.';
                  }
                  if (value.trim().length > 2000) {
                    return 'Use 2000 characters or fewer.';
                  }
                  return null;
                },
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _published,
                onChanged: (value) => setState(() => _published = value),
                title: const Text('Visible to the public'),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Save')),
      ],
    );
  }
}
