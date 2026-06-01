import 'dart:convert';
import '../models/fitness_data.dart';

class DataParsingService {
  static FitnessData parseJsonData(String jsonString, String deviceName) {
    try {
      return FitnessData.fromJson(jsonString, deviceName);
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

  static FitnessData parseRawBytes(List<int> bytes, String deviceName) {
    try {
      final jsonString = utf8.decode(bytes);
      return parseJsonData(jsonString, deviceName);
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

  static String formatFitnessData(FitnessData data) {
    return '''
Device: ${data.deviceName}
━━━━━━━━━━━━━━━━━━━━
❤️  Heart Rate: ${data.heartRate} bpm
👣 Steps: ${data.steps}
📍 Distance: ${data.distance.toStringAsFixed(2)} km
🔥 Calories: ${data.calories} kcal
😴 Sleep: ${data.sleep} minutes
⏰ Time: ${data.timestamp.toLocal()}
    ''';
  }

  static Map<String, dynamic> extractCustomData(Map<String, dynamic> rawData) {
    final extracted = <String, dynamic>{};
    
    final knownKeys = {
      'heartRate', 'hr', 'heart_rate',
      'steps', 'step_count', 'stepsCount',
      'distance', 'distanceKm', 'distance_km',
      'calories', 'kcal', 'energy',
      'sleep', 'sleepTime', 'sleep_time',
      'timestamp', 'time', 'dateTime',
    };

    rawData.forEach((key, value) {
      if (!knownKeys.contains(key)) {
        extracted[key] = value;
      }
    });

    return extracted;
  }
}
