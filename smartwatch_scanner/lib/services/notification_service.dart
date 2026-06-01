import 'dart:io';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'functional_assessment_service.dart';

class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  final _plugin = FlutterLocalNotificationsPlugin();
  final Map<String, DateTime> _lastNotified = {};

  static const _channelId = 'health_alerts';
  static const _channelName = 'Оповещения о здоровье';
  static const _cooldown = Duration(minutes: 5);

  // Notification IDs
  static const _idHighHr = 1;
  static const _idLowHr = 2;
  static const _idOutliers = 3;

  Future<void> initialize() async {
    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosSettings = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );

    await _plugin.initialize(
      const InitializationSettings(
        android: androidSettings,
        iOS: iosSettings,
      ),
    );

    if (Platform.isAndroid) {
      final androidPlugin =
          _plugin.resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      await androidPlugin?.requestNotificationsPermission();
      await androidPlugin?.createNotificationChannel(
        const AndroidNotificationChannel(
          _channelId,
          _channelName,
          importance: Importance.high,
          enableVibration: true,
        ),
      );
    }
  }

  Future<void> checkHeartRate(int bpm) async {
    if (bpm > 130) {
      if (_canNotify('high_hr_critical')) {
        await _show(
          _idHighHr,
          'Критически высокий пульс',
          'Пульс $bpm bpm — значительно выше нормы. Рекомендуется отдых.',
        );
      }
    } else if (bpm > 100) {
      if (_canNotify('high_hr')) {
        await _show(
          _idHighHr,
          'Высокий пульс',
          'Пульс $bpm bpm. Возможна тахикардия — снизьте нагрузку.',
        );
      }
    } else if (bpm < 50) {
      if (_canNotify('low_hr')) {
        await _show(
          _idLowHr,
          'Низкий пульс',
          'Пульс $bpm bpm. Возможна брадикардия — обратите внимание на самочувствие.',
        );
      }
    }
  }

  Future<void> checkOutliers(PulseMetrics metrics) async {
    if (metrics.count < 10) return;
    if (metrics.outlierPercent > 20) {
      if (_canNotify('outliers')) {
        final pct = metrics.outlierPercent.toStringAsFixed(1);
        await _show(
          _idOutliers,
          'Аномальные данные пульса',
          'Выброс в $pct% замеров за сегодня. Проверьте качество считывания.',
        );
      }
    }
  }

  bool _canNotify(String id) {
    final last = _lastNotified[id];
    if (last == null || DateTime.now().difference(last) >= _cooldown) {
      _lastNotified[id] = DateTime.now();
      return true;
    }
    return false;
  }

  Future<void> _show(int id, String title, String body) async {
    await _plugin.show(
      id,
      title,
      body,
      NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          _channelName,
          importance: Importance.high,
          priority: Priority.high,
          icon: '@mipmap/ic_launcher',
        ),
        iOS: const DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        ),
      ),
    );
  }
}
