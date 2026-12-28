import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/providers/seismic_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/shaking.dart';
import '../../../models/node_report.dart';
import '../../../services/admin_auth_service.dart';
import '../../../services/node_admin_service.dart';
import '../../../shared/widgets/location_chip.dart';
import '../../analytics/screens/analytics_screen.dart';
import '../../dashboard/widgets/kpi_grid.dart';
import '../../history/screens/history_screen.dart';
import '../widgets/node_status_panel.dart';
import 'admin_activities_screen.dart';
import 'admin_dashboard_screen.dart';
import 'admin_estimator_screen.dart';
import 'admin_location_screen.dart';
import 'admin_periods_screen.dart';
import 'admin_specs_screen.dart';

class AdminHomeScreen extends StatefulWidget {
  const AdminHomeScreen({super.key});

  @override
  State<AdminHomeScreen> createState() => _AdminHomeScreenState();
}

class _AdminHomeScreenState extends State<AdminHomeScreen> {
  final _node = NodeAdminService();
  final _report = ValueNotifier(const NodeReportState.loading());
  StreamSubscription<NodeReport?>? _reportSubscription;
  bool _isCheckingAccess = true;
  String? _accessError;

  @override
  void initState() {
    super.initState();
    _verifyAccess();
  }

  @override
  void dispose() {
    _reportSubscription?.cancel();
    _report.dispose();
    super.dispose();
  }

  Future<void> _verifyAccess() async {
    try {
      await AdminAuthService().verifyCurrentAdmin();
      if (!mounted) return;
      _reportSubscription = _node.watchReport().listen(
        (report) => _report.value = NodeReportState(report),
        onError: (Object error) {
          debugPrint('Node report: $error');
          _report.value = const NodeReportState(null);
        },
      );
      setState(() => _isCheckingAccess = false);
    } on FirebaseAuthException catch (error) {
      if (mounted) {
        setState(() {
          _accessError = error.message ?? error.code;
          _isCheckingAccess = false;
        });
      }
    } on AdminAccessDeniedException catch (error) {
      if (mounted) {
        setState(() {
          _accessError = error.toString();
          _isCheckingAccess = false;
        });
      }
    }
  }

  Future<void> _signOut() async {
    try {
      // The rules refuse the report after signing out.
      await _reportSubscription?.cancel();
      await AdminAuthService().signOut();
      if (mounted) Navigator.of(context).pop();
    } on FirebaseAuthException catch (error) {
      if (mounted) _showMessage(error.message ?? error.code);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    if (_isCheckingAccess) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    if (_accessError != null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Admin access required')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.lock_outline, size: 40),
                const SizedBox(height: 12),
                Text(_accessError!, textAlign: TextAlign.center),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Return'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Operations dashboard'),
        actions: [
          IconButton(
            tooltip: 'Sign out',
            onPressed: _signOut,
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: AdminOverview(
        report: _report,
        pages: [
          AdminPage(
            'Node location',
            'Name and place shown to the public',
            Icons.location_on_outlined,
            (_) => AdminLocationScreen(
              onSelect: _node.selectLocation,
              onAdd: _node.addLocation,
              onRemove: _node.removeLocation,
            ),
          ),
          AdminPage(
            'Specifications',
            'The 11 expert requirements',
            Icons.checklist_rounded,
            (_) => AdminSpecsScreen(report: _report),
          ),
          AdminPage(
            'Period comparison',
            'Days, months and years',
            Icons.calendar_month_outlined,
            (_) => AdminPeriodsScreen(report: _report),
          ),
          AdminPage(
            'Expected shaking',
            'Next 7 days, from past earthquakes',
            Icons.calculate_outlined,
            (_) => AdminEstimatorScreen(model: ShakingModel.instance),
          ),
          AdminPage(
            'Analytics',
            'PGA and event counts',
            Icons.analytics_outlined,
            (_) => const AnalyticsScreen(),
          ),
          AdminPage(
            'Events',
            'Detected earthquakes',
            Icons.table_rows_outlined,
            (_) => const HistoryScreen(),
          ),
          AdminPage(
            'Announcements',
            'Create and publish notices',
            Icons.campaign_outlined,
            (_) => const AdminAnnouncementsScreen(),
          ),
          AdminPage(
            'Activities',
            'Recent admin actions',
            Icons.history,
            (_) => AdminActivitiesScreen(watch: _node.watchActivities),
          ),
        ],
      ),
    );
  }
}

class AdminPage {
  final String title;
  final String subtitle;
  final IconData icon;
  final WidgetBuilder builder;
  const AdminPage(this.title, this.subtitle, this.icon, this.builder);
}

/// The admin home, in the order of the node's own admin page: location, key
/// numbers, node status; the larger panels are pages.
class AdminOverview extends StatelessWidget {
  final ValueListenable<NodeReportState> report;
  final List<AdminPage> pages;
  const AdminOverview({super.key, required this.report, required this.pages});

  @override
  Widget build(BuildContext context) {
    final error = context.select<SeismicProvider, String?>(
      (p) => p.sensorError,
    );
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const LocationChip(),
        if (error != null) ...[
          Text(
            'Sensor error: $error',
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
          const SizedBox(height: 12),
        ],
        const KpiGrid(admin: true),
        const SizedBox(height: 18),
        ValueListenableBuilder(
          valueListenable: report,
          builder: (_, state, _) => NodeStatusPanel(state),
        ),
        const SizedBox(height: 8),
        const PanelTitle('Admin pages'),
        const SizedBox(height: 10),
        TwoColumns([
          for (final page in pages)
            _AdminPageCard(
              title: page.title,
              subtitle: page.subtitle,
              icon: page.icon,
              onTap: () => Navigator.of(
                context,
              ).push(MaterialPageRoute<void>(builder: page.builder)),
            ),
        ]),
      ],
    );
  }
}

class _AdminPageCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;

  const _AdminPageCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: AppColors.accent),
              const SizedBox(height: 8),
              Text(
                title,
                style: Theme.of(
                  context,
                ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
              ),
              Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
      ),
    );
  }
}
