import 'dart:convert';

class FitnessData {
  final String deviceName;
  final int heartRate;
  final int steps;
  final double distance;
  final int calories;
  final int sleep;
  final DateTime timestamp;
  final Map<String, dynamic> rawData;

  FitnessData({
    required this.deviceName,
    required this.heartRate,
    required this.steps,
    required this.distance,
    required this.calories,
    required this.sleep,
    required this.timestamp,
    required this.rawData,
  });

  factory FitnessData.fromJson(String jsonString, String deviceName) {
    try {
      final json = jsonDecode(jsonString) as Map<String, dynamic>;
      return FitnessData(
        deviceName: deviceName,
        heartRate: json['heartRate'] ?? json['hr'] ?? 0,
        steps: json['steps'] ?? 0,
        distance: (json['distance'] ?? 0).toDouble(),
        calories: json['calories'] ?? json['kcal'] ?? 0,
        sleep: json['sleep'] ?? 0,
        timestamp: DateTime.tryParse(json['timestamp'] ?? '') ?? DateTime.now(),
        rawData: json,
      );
    } catch (e) {
      return FitnessData(
        deviceName: deviceName,
        heartRate: 0,
        steps: 0,
        distance: 0,
        calories: 0,
        sleep: 0,
        timestamp: DateTime.now(),
        rawData: {},
      );
    }
  }

  Map<String, dynamic> toJson() => {
    'deviceName': deviceName,
    'heartRate': heartRate,
    'steps': steps,
    'distance': distance,
    'calories': calories,
    'sleep': sleep,
    'timestamp': timestamp.toIso8601String(),
  };

  @override
  String toString() => jsonEncode(toJson());
}
