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
