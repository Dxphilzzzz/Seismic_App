import 'package:material_ui/material_ui.dart';

import '../../../core/utils/shaking.dart';
import '../../analytics/widgets/next_days_card.dart';
import '../widgets/node_status_panel.dart';

/// Admin page with the same "Expected Shaking: Next 7 Days" card as the
/// Analytics tab. It has no connection to the alarm.
class AdminEstimatorScreen extends StatelessWidget {
  final ShakingModel? model;
  const AdminEstimatorScreen({super.key, required this.model});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Expected Shaking')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (model case final model?)
            NextDaysCard(model)
          else
            const EmptyCard('The model file is not available in this app.'),
        ],
      ),
    );
  }
}
