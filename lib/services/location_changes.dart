import '../models/node_place.dart';

/// Changes of the public location (/locations), each one atomic multi-path
/// update. The web twin is Seismic-web/src/lib/locations.ts: keep them in step.
class LocationChanges {
  final String activityId;
  final String actorEmail;

  /// Firebase's server timestamp.
  final Object now;

  const LocationChanges({
    required this.activityId,
    required this.actorEmail,
    required this.now,
  });

  /// Null = the node's own label.
  Map<String, Object?> select(NodePlace? place) => {
    'locations/current': place?.id,
    ..._log(
      place == null
          ? "Public location set to the node's own label"
          : 'Public location set to “${place.label}”',
    ),
  };

  Map<String, Object?> add(NodePlace place, {required bool show}) => {
    'locations/saved/${place.id}': {'name': place.name, 'place': place.place},
    if (show) 'locations/current': place.id,
    ..._log(
      'Added location “${place.label}”${show ? ' and showed it to the public' : ''}',
    ),
  };

  Map<String, Object?> remove(NodePlace place, {required bool isCurrent}) => {
    'locations/saved/${place.id}': null,
    if (isCurrent) 'locations/current': null,
    ..._log('Removed location “${place.label}”'),
  };

  Map<String, Object?> _log(String message) => {
    'activityLogs/$activityId': {
      'type': 'location_changed',
      'message': message,
      'timestamp': now,
      'actor': actorEmail,
    },
  };
}
