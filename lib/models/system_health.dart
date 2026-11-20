class SystemHealth {
  final double batteryPercentage;
  final bool isCharging;
  final double solarInputPower;

  SystemHealth({
    required this.batteryPercentage,
    required this.isCharging,
    required this.solarInputPower,
  });
}
