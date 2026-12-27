import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/format.dart';
import '../../../services/node_admin_service.dart';

/// "Activities": recent administrator actions on the website and in this app.
class AdminActivitiesScreen extends StatefulWidget {
  final Stream<List<Activity>> Function() watch;
  const AdminActivitiesScreen({super.key, required this.watch});

  @override
  State<AdminActivitiesScreen> createState() => _AdminActivitiesScreenState();
}

class _AdminActivitiesScreenState extends State<AdminActivitiesScreen> {
  late final Stream<List<Activity>> _activities = widget.watch();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Activities')),
      body: StreamBuilder(
        stream: _activities,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(child: Text('Could not load the activities.'));
          }
          final activities = snapshot.data;
          if (activities == null) {
            return const Center(child: CircularProgressIndicator());
          }
          if (activities.isEmpty) {
            return const Center(child: Text('No activities yet.'));
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: activities.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, i) => Card(
              child: ListTile(
                leading: const Icon(Icons.history, color: AppColors.accent),
                title: Text(activities[i].message),
                subtitle: Text(
                  '${formatDateTime(activities[i].time)} · ${activities[i].actor}',
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
