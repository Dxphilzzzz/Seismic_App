import 'package:flutter_test/flutter_test.dart';
import 'package:seismic_app/models/seismic_data.dart';

void main() {
  test('classifies readings at the web dashboard thresholds', () {
    expect(classifyIntensity(10.49), AlertLevel.normal);
    expect(classifyIntensity(10.5), AlertLevel.moderate);
    expect(classifyIntensity(11.99), AlertLevel.moderate);
    expect(classifyIntensity(12), AlertLevel.critical);
  });
}
