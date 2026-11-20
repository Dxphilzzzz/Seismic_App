import 'package:hive_flutter/hive_flutter.dart';
import '../models/seismic_data.dart';

class StorageService {
  static const String _boxName = 'seismic_data_box';

  static Future<void> init() async {
    await Hive.initFlutter();
    Hive.registerAdapter(SeismicDataAdapter());
    await Hive.openBox<SeismicData>(_boxName);
  }

  static Box<SeismicData> getBox() {
    return Hive.box<SeismicData>(_boxName);
  }

  static Future<void> saveSeismicData(SeismicData data) async {
    final box = getBox();
    await box.put(data.id, data);

    // Keep max 1000 items
    if (box.length > 1000) {
      // Find oldest key
      var oldestKey = box.keys.first;
      await box.delete(oldestKey);
    }
  }

  static List<SeismicData> getHistoricalData() {
    final box = getBox();
    return box.values.toList()
      ..sort((a, b) => a.timestamp.compareTo(b.timestamp));
  }
}
