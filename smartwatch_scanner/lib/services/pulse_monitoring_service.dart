import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';

import '../models/pulse_reading.dart';
import '../models/user_profile.dart';
import 'functional_assessment_service.dart';
import 'notification_service.dart';
import 'api_service.dart';

class PulseMonitoringService {
  PulseMonitoringService._();

  static final PulseMonitoringService instance = PulseMonitoringService._();

  final FunctionalAssessmentService _assessmentService =
      FunctionalAssessmentService();

  final List<PulseReading> _todayReadings = [];
  UserProfile? _profile;
  bool _isInitialized = false;
  bool _isContinuousMonitoring = false;
  Timer? _timer;
  int? _latestPulse;

  bool get isContinuousMonitoring => _isContinuousMonitoring;
  int? get latestPulse => _latestPulse;
  UserProfile? get profile => _profile;
  List<PulseReading> get todayReadings => List.unmodifiable(_todayReadings);

  PulseMetrics get currentMetrics =>
      _assessmentService.calculateMetrics(_todayReadings);

  FunctionalAssessment evaluateCurrentState() {
    return _assessmentService.evaluate(currentMetrics, profile: _profile);
  }

  Future<void> initialize() async {
    if (_isInitialized) {
      return;
    }

    _profile = await _loadProfile();
    final loadedReadings = await _loadTodayReadings();
    _todayReadings
      ..clear()
      ..addAll(loadedReadings);

    if (_todayReadings.isNotEmpty) {
      _latestPulse = _todayReadings.last.bpm;
    }

    _isInitialized = true;
  }

  Future<void> saveProfile(UserProfile profile) async {
    _profile = profile;
    final file = await _profileFile();
    await file.writeAsString(jsonEncode(profile.toJson()));
  }

  Future<void> ingestPulse(int bpm, {String source = 'unknown'}) async {
    if (bpm <= 0 || bpm > 240) {
      return;
    }

    await initialize();

    final reading = PulseReading(
      bpm: bpm,
      timestamp: DateTime.now(),
      source: source,
    );

    _todayReadings.add(reading);
    _latestPulse = bpm;
    await _saveTodayReadings();

    await NotificationService.instance.checkHeartRate(bpm);
    if (_todayReadings.length >= 10) {
      await NotificationService.instance.checkOutliers(currentMetrics);
    }

    unawaited(
      ApiService.instance.sendPulse(
        bpm: bpm,
        source: source,
        recordedAt: reading.timestamp,
      ),
    );
  }

  Future<void> addSinglePulse(int bpm) async {
    await ingestPulse(bpm, source: 'single_measurement');
  }

  Future<void> startContinuousMonitoring({
    Duration interval = const Duration(minutes: 5),
  }) async {
    await initialize();
    if (_isContinuousMonitoring) {
      return;
    }

    _isContinuousMonitoring = true;

    _timer = Timer.periodic(interval, (_) async {
      if (_latestPulse == null) {
        return;
      }
      await ingestPulse(_latestPulse!, source: 'day_monitoring');
    });
  }

  Future<void> stopContinuousMonitoring() async {
    _timer?.cancel();
    _timer = null;
    _isContinuousMonitoring = false;
  }

  Future<String> exportCurrentDayJson() async {
    await initialize();

    final file = await _dailyExportFile();
    final payload = {
      'date': DateFormat('yyyy-MM-dd').format(DateTime.now()),
      'profile': _profile?.toJson(),
      'metrics': currentMetrics.toJson(),
      'assessment': evaluateCurrentState().toJson(),
      'readings': _todayReadings.map((item) => item.toJson()).toList(),
    };

    await file.writeAsString(
      const JsonEncoder.withIndent('  ').convert(payload),
    );

    return file.path;
  }

  Future<List<File>> listSavedExportFiles() async {
    await initialize();
    final dir = await _appDataDir();
    final entities = await dir.list().toList();

    final files = entities.whereType<File>().where((file) {
      final fileName = file.uri.pathSegments.isEmpty
          ? ''
          : file.uri.pathSegments.last;
      return fileName.startsWith('pulse_day_') && fileName.endsWith('.json');
    }).toList();

    files.sort((a, b) => b.path.compareTo(a.path));
    return files;
  }

  Future<String> readSavedJsonFile(String path) async {
    final file = File(path);
    if (!await file.exists()) {
      return '';
    }
    return file.readAsString();
  }

  Future<void> clearTodayReadings() async {
    _todayReadings.clear();
    _latestPulse = null;
    await _saveTodayReadings();
  }

  Future<void> _saveTodayReadings() async {
    final file = await _todayReadingsFile();
    final data = {
      'date': DateFormat('yyyy-MM-dd').format(DateTime.now()),
      'readings': _todayReadings.map((item) => item.toJson()).toList(),
    };
    await file.writeAsString(jsonEncode(data));
  }

  Future<List<PulseReading>> _loadTodayReadings() async {
    try {
      final file = await _todayReadingsFile();
      if (!await file.exists()) {
        return [];
      }

      final content = await file.readAsString();
      final json = jsonDecode(content) as Map<String, dynamic>;

      final date = (json['date'] ?? '') as String;
      final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
      if (date != today) {
        return [];
      }

      final list = (json['readings'] as List<dynamic>? ?? []);
      return list
          .map((item) => PulseReading.fromJson(item as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<UserProfile?> _loadProfile() async {
    try {
      final file = await _profileFile();
      if (!await file.exists()) {
        return null;
      }

      final content = await file.readAsString();
      return UserProfile.fromJson(jsonDecode(content) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  Future<File> _profileFile() async {
    final dir = await _appDataDir();
    return File('${dir.path}${Platform.pathSeparator}user_profile.json');
  }

  Future<File> _todayReadingsFile() async {
    final dir = await _appDataDir();
    return File('${dir.path}${Platform.pathSeparator}today_pulse_data.json');
  }

  Future<File> _dailyExportFile() async {
    final dir = await _appDataDir();
    final date = DateFormat('yyyy-MM-dd').format(DateTime.now());
    return File('${dir.path}${Platform.pathSeparator}pulse_day_$date.json');
  }

  Future<Directory> _appDataDir() async {
    final baseDir = await getApplicationDocumentsDirectory();
    final dir = Directory(
      '${baseDir.path}${Platform.pathSeparator}functional_state',
    );
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }
}
