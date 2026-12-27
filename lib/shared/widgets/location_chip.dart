import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/providers/seismic_provider.dart';
import '../../core/theme/app_colors.dart';

/// The node's public name and place, as on the node's dashboard and the
/// website. Nothing until it is known.
class LocationChip extends StatelessWidget {
  const LocationChip({super.key});

  @override
  Widget build(BuildContext context) {
    final label = context.select<SeismicProvider, String?>(
      (p) => p.locations.shown?.label,
    );
    if (label == null || label.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          const Icon(
            Icons.location_on_outlined,
            size: 18,
            color: AppColors.accent,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: AppColors.bodyText,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
