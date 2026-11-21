import 'package:material_ui/material_ui.dart';

import '../widgets/announcement_feed.dart';

class PublicAnnouncementsScreen extends StatelessWidget {
  const PublicAnnouncementsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Announcements')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: const [AnnouncementFeed(showHeader: false)],
      ),
    );
  }
}
