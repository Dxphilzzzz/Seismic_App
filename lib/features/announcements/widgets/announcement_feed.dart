import 'package:material_ui/material_ui.dart';

import '../../../core/firebase/firebase_configuration.dart';
import '../../../core/theme/app_colors.dart';
import '../../../models/announcement.dart';
import '../../../services/announcement_service.dart';
import '../screens/public_announcements_screen.dart';

/// The same names and colours as the web app's announcement banner.
({String label, IconData icon, Color color}) toneStyle(AnnouncementTone tone) =>
    switch (tone) {
      AnnouncementTone.info => (
        label: 'Information',
        icon: Icons.info_outline_rounded,
        color: const Color(0xFF4338CA),
      ),
      AnnouncementTone.maintenance => (
        label: 'Maintenance',
        icon: Icons.build_outlined,
        color: const Color(0xFF0369A1),
      ),
      AnnouncementTone.warning => (
        label: 'Warning',
        icon: Icons.warning_amber_rounded,
        color: const Color(0xFFB45309),
      ),
    };

class AnnouncementFeed extends StatefulWidget {
  final int? limit;
  final bool showHeader;

  const AnnouncementFeed({super.key, this.limit, this.showHeader = true});

  @override
  State<AnnouncementFeed> createState() => _AnnouncementFeedState();
}

class _AnnouncementFeedState extends State<AnnouncementFeed> {
  late final Stream<List<Announcement>>? _announcements;

  @override
  void initState() {
    super.initState();
    _announcements = FirebaseConfiguration.isConfigured
        ? AnnouncementService().watchPublicAnnouncements()
        : null;
  }

  @override
  Widget build(BuildContext context) {
    if (_announcements == null) {
      return _FeedMessage(
        icon: Icons.campaign_outlined,
        message:
            'Public announcements will appear here when Firebase is set up.',
      );
    }

    return StreamBuilder<List<Announcement>>(
      stream: _announcements,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _FeedMessage(
            icon: Icons.error_outline,
            message: 'Could not load announcements: ${snapshot.error}',
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final announcements = snapshot.data!;
        final visible = widget.limit == null
            ? announcements
            : announcements.take(widget.limit!).toList();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (widget.showHeader)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Public announcements',
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                    TextButton(
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const PublicAnnouncementsScreen(),
                          ),
                        );
                      },
                      child: const Text('View all'),
                    ),
                  ],
                ),
              ),
            if (visible.isEmpty)
              const _FeedMessage(
                icon: Icons.campaign_outlined,
                message: 'There are no public announcements right now.',
              )
            else
              ...visible.map((announcement) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _AnnouncementCard(announcement: announcement),
                );
              }),
          ],
        );
      },
    );
  }
}

class _AnnouncementCard extends StatelessWidget {
  final Announcement announcement;

  const _AnnouncementCard({required this.announcement});

  @override
  Widget build(BuildContext context) {
    final updated = DateTime.fromMillisecondsSinceEpoch(
      announcement.updatedAt,
    ).toLocal();
    final date =
        '${updated.year}-${updated.month.toString().padLeft(2, '0')}-${updated.day.toString().padLeft(2, '0')}';

    final tone = toneStyle(announcement.tone);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(tone.icon, size: 18, color: tone.color),
                const SizedBox(width: 6),
                Text(
                  tone.label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: tone.color,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              announcement.title,
              style: Theme.of(
                context,
              ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Text(announcement.message),
            const SizedBox(height: 10),
            Text(
              'Updated $date',
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: AppColors.secondaryText),
            ),
          ],
        ),
      ),
    );
  }
}

class _FeedMessage extends StatelessWidget {
  final IconData icon;
  final String message;

  const _FeedMessage({required this.icon, required this.message});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Icon(icon, color: AppColors.secondaryText),
            const SizedBox(width: 12),
            Expanded(child: Text(message)),
          ],
        ),
      ),
    );
  }
}
