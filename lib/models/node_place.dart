/// A node name and place, e.g. "Davao City Node 1 · Davao City".
class NodePlace {
  /// Key in /locations/saved; null for the node's own label.
  final String? id;
  final String name;
  final String place;
  const NodePlace({this.id, required this.name, required this.place});

  String get label => [name, place].where((s) => s.isNotEmpty).join(' · ');

  static NodePlace? tryParse(Object? value, {String? id}) {
    if (value is! Map) return null;
    final name = value['name'];
    final place = value['place'];
    return name is String && place is String
        ? NodePlace(id: id, name: name, place: place)
        : null;
  }
}

/// The public location label: chosen by an administrator on the website or in
/// this app (/locations), else the node's own label (/nodeLabel).
class NodeLocations {
  final NodePlace? nodeLabel;
  final List<NodePlace> saved;
  final String? currentId;

  /// /locations was read (the rules allow it).
  final bool available;

  const NodeLocations({
    this.nodeLabel,
    this.saved = const [],
    this.currentId,
    this.available = false,
  });

  NodePlace? get current => saved.where((l) => l.id == currentId).firstOrNull;
  NodePlace? get shown => current ?? nodeLabel;

  /// [value] of /nodeLabel: `{nodeId: {name, place}}`, the first node.
  NodeLocations withNodeLabel(Object? value) => NodeLocations(
    nodeLabel: value is Map && value.isNotEmpty
        ? NodePlace.tryParse(value.values.first)
        : null,
    saved: saved,
    currentId: currentId,
    available: available,
  );

  /// [value] of /locations: `{saved: {id: {name, place}}, current: id}`.
  NodeLocations withLocations(Object? value) {
    final data = value is Map ? value : const {};
    final entries = data['saved'] is Map ? data['saved'] as Map : const {};
    final ids = [for (final id in entries.keys) '$id']..sort();
    return NodeLocations(
      nodeLabel: nodeLabel,
      saved: [for (final id in ids) ?NodePlace.tryParse(entries[id], id: id)],
      currentId: data['current'] is String ? data['current'] as String : null,
      available: true,
    );
  }
}
