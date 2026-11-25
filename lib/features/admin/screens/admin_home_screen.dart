import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/firebase/firebase_configuration.dart';
import '../../../core/providers/seismic_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../services/admin_auth_service.dart';
import '../../analytics/screens/analytics_screen.dart';
import '../../history/screens/history_screen.dart';
import 'admin_announcement_logs_screen.dart';
import 'admin_dashboard_screen.dart';
import 'admin_sensor_status_screen.dart';

class AdminHomeScreen extends StatefulWidget {
  const AdminHomeScreen({super.key});

  @override
  State<AdminHomeScreen> createState() => _AdminHomeScreenState();
}

class _AdminHomeScreenState extends State<AdminHomeScreen> {
  bool _isCheckingAccess = true;
  String? _accessError;

  @override
  void initState() {
    super.initState();
    _verifyAccess();
  }

  Future<void> _verifyAccess() async {
    try {
      await AdminAuthService().verifyCurrentAdmin();
      if (mounted) setState(() => _isCheckingAccess = false);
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
      await AdminAuthService().signOut();
      if (mounted) Navigator.of(context).pop();
    } on FirebaseAuthException catch (error) {
      if (mounted) _showMessage(error.message ?? error.code);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  void _openPage(Widget page) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => page),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isCheckingAccess) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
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
        title: const Text('Admin dashboard'),
        actions: [
          IconButton(
            tooltip: 'Sign out',
            onPressed: _signOut,
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Monitoring overview',
            style: Theme.of(context)
                .textTheme
                .titleLarge
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 14),
          _buildLiveSummary(),
          const SizedBox(height: 18),
          Text(
            'Admin pages',
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, constraints) {
              final columns = constraints.maxWidth >= 600 ? 3 : 2;
              return GridView.count(
                crossAxisCount: columns,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                childAspectRatio: columns == 2 ? 1.65 : 1.8,
                children: [
                  _AdminPageCard(
                    title: 'Analytics',
                    subtitle: 'Readings and trends',
                    icon: Icons.analytics_outlined,
                    onTap: () => _openPage(const AnalyticsScreen()),
                  ),
                  _AdminPageCard(
                    title: 'Events',
                    subtitle: 'Sensor event history',
                    icon: Icons.table_rows_outlined,
                    onTap: () => _openPage(const HistoryScreen()),
                  ),
                  _AdminPageCard(
                    title: 'Announcements',
                    subtitle: 'Create and publish notices',
                    icon: Icons.campaign_outlined,
                    onTap: () => _openPage(const AdminAnnouncementsScreen()),
                  ),
                  _AdminPageCard(
                    title: 'Announcement logs',
                    subtitle: 'Review admin activity',
                    icon: Icons.history,
                    onTap: () => _openPage(const AdminAnnouncementLogsScreen()),
                  ),
                  _AdminPageCard(
                    title: 'Sensor status',
                    subtitle: 'Device and stream health',
                    icon: Icons.memory_rounded,
                    onTap: () => _openPage(const AdminSensorStatusScreen()),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildLiveSummary() {
    return Consumer<SeismicProvider>(
      builder: (context, provider, child) {
        final reading = provider.currentData;
        final isAvailable = provider.isSensorAvailable;
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      isAvailable
                          ? Icons.cloud_done_outlined
                          : Icons.cloud_off_outlined,
                      color: isAvailable
                          ? AppColors.normalGreen
                          : AppColors.secondaryText,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        isAvailable
                            ? 'Sensor stream active'
                            : 'Sensor stream waiting for recent readings',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  reading == null
                      ? '${provider.historicalData.length} stored readings'
                      : 'Latest intensity ${reading.intensity.toStringAsFixed(2)} m/s² · ${provider.historicalData.length} stored readings',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 6),
                Text(
                  'Source: ${provider.sensorSource}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                if (provider.sensorError != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    'Sensor error: ${provider.sensorError}',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ],
                if (!FirebaseConfiguration.isConfigured) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Firebase is not configured; shared admin features are unavailable.',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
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
              Icon(icon, color: AppColors.primaryBlue),
              const SizedBox(height: 8),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context)
                    .textTheme
                    .titleSmall
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
