import 'package:material_ui/material_ui.dart';

import '../../../core/firebase/firebase_configuration.dart';
import '../../../core/theme/app_colors.dart';
import '../../../models/announcement.dart';
import '../../../services/announcement_service.dart';

class AdminAnnouncementLogsScreen extends StatefulWidget {
  final String? announcementId;

  const AdminAnnouncementLogsScreen({super.key, this.announcementId});

  @override
  State<AdminAnnouncementLogsScreen> createState() =>
      _AdminAnnouncementLogsScreenState();
}

class _AdminAnnouncementLogsScreenState
    extends State<AdminAnnouncementLogsScreen> {
  late final Stream<List<AnnouncementLog>>? _logs;

  @override
  void initState() {
    super.initState();
    _logs = FirebaseConfiguration.isConfigured
        ? AnnouncementService().watchAnnouncementLogs(
            announcementId: widget.announcementId,
          )
        : null;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Announcement history')),
      body: _logs == null
          ? const Center(child: Text('Firebase is not configured.'))
          : StreamBuilder<List<AnnouncementLog>>(
              stream: _logs,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        'Could not load announcement history: ${snapshot.error}',
                      ),
                    ),
                  );
                }
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final logs = snapshot.data!;
                if (logs.isEmpty) {
                  return const Center(
                    child: Text('Announcement changes will appear here.'),
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: logs.length,
                  separatorBuilder: (context, index) =>
                      const SizedBox(height: 8),
                  itemBuilder: (context, index) => _LogCard(log: logs[index]),
                );
              },
            ),
    );
  }
}

class _LogCard extends StatelessWidget {
  final AnnouncementLog log;

  const _LogCard({required this.log});

  @override
  Widget build(BuildContext context) {
    final date = DateTime.fromMillisecondsSinceEpoch(log.timestamp).toLocal();
    final dateLabel = date.toString();
    final actionLabel = switch (log.action) {
      'created' => 'Created draft',
      'updated' => 'Updated',
      'published' => 'Published',
      'unpublished' => 'Unpublished',
      'deleted' => 'Deleted',
      _ => log.action,
    };

    return Card(
      child: ListTile(
        leading: Icon(
          log.action == 'deleted'
              ? Icons.delete_outline
              : log.action == 'published'
              ? Icons.campaign_outlined
              : Icons.edit_note_outlined,
          color: log.action == 'deleted'
              ? AppColors.criticalRed
              : AppColors.primaryBlue,
        ),
        title: Text(log.title),
        subtitle: Text(
          '$actionLabel by ${log.actorEmail.isEmpty ? log.actorUid : log.actorEmail}\n'
          '${dateLabel.length >= 16 ? dateLabel.substring(0, 16) : dateLabel}',
        ),
        isThreeLine: true,
      ),
    );
  }
}
