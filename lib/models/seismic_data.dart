import 'package:hive/hive.dart';

enum AlertLevel { normal, moderate, high, critical }

AlertLevel classifyIntensity(double intensity) {
  if (intensity >= 12) return AlertLevel.critical;
  if (intensity >= 10.5) return AlertLevel.moderate;
  return AlertLevel.normal;
}

class SeismicData {
  final String id;
  final DateTime timestamp;
  final double x;
  final double y;
  final double z;
  final double intensity;
  final AlertLevel level;

  SeismicData({
    required this.id,
    required this.timestamp,
    required this.x,
    required this.y,
    required this.z,
    required this.intensity,
    required this.level,
  });

  factory SeismicData.fromRealtimeDatabase(String id, Object? value) {
    if (value is! Map) {
      throw const FormatException('Sensor reading is not an object.');
    }

    final data = <String, Object?>{};
    value.forEach((key, value) {
      if (key is String) data[key] = value;
    });

    final magnitude = data['magnitude'];
    final x = data['x'];
    final y = data['y'];
    final z = data['z'];
    final status = data['status'];
    final timestamp = data['timestamp'];
    const statuses = {'WEAK', 'MODERATE', 'STRONG'};

    if (magnitude is! num ||
        x is! num ||
        y is! num ||
        z is! num ||
        status is! String ||
        !statuses.contains(status) ||
        timestamp is! num) {
      throw const FormatException('Sensor reading data is incomplete.');
    }

    final timestampValue = timestamp.toInt();
    final timestampMillis = timestampValue < 10000000000
        ? timestampValue * 1000
        : timestampValue;
    final intensity = magnitude.toDouble();

    return SeismicData(
      id: id,
      timestamp: DateTime.fromMillisecondsSinceEpoch(timestampMillis),
      x: x.toDouble(),
      y: y.toDouble(),
      z: z.toDouble(),
      intensity: intensity,
      level: classifyIntensity(intensity),
    );
  }
}

class SeismicDataAdapter extends TypeAdapter<SeismicData> {
  @override
  final int typeId = 0;

  @override
  SeismicData read(BinaryReader reader) {
    return SeismicData(
      id: reader.readString(),
      timestamp: DateTime.fromMillisecondsSinceEpoch(reader.readInt()),
      x: reader.readDouble(),
      y: reader.readDouble(),
      z: reader.readDouble(),
      intensity: reader.readDouble(),
      level: AlertLevel.values[reader.readInt()],
    );
  }

  @override
  void write(BinaryWriter writer, SeismicData obj) {
    writer.writeString(obj.id);
    writer.writeInt(obj.timestamp.millisecondsSinceEpoch);
    writer.writeDouble(obj.x);
    writer.writeDouble(obj.y);
    writer.writeDouble(obj.z);
    writer.writeDouble(obj.intensity);
    writer.writeInt(obj.level.index);
  }
}
