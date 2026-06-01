import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart' as flutter_blue;

import '../models/fitness_data.dart';
import 'pulse_monitoring_service.dart';

class BluetoothService with WidgetsBindingObserver {
  BluetoothService._();

  static final BluetoothService instance = BluetoothService._();

  static const Duration _foregroundReadInterval = Duration(seconds: 4);
  static const Duration _backgroundReadInterval = Duration(seconds: 12);

  final ValueNotifier<flutter_blue.BluetoothDevice?> connectedDeviceNotifier =
      ValueNotifier<flutter_blue.BluetoothDevice?>(null);
  final ValueNotifier<bool> isConnectingNotifier = ValueNotifier<bool>(false);

  final List<StreamSubscription<List<int>>> _characteristicSubscriptions = [];
  final List<flutter_blue.BluetoothCharacteristic> _readableCharacteristics =
      [];
  StreamSubscription<flutter_blue.BluetoothConnectionState>? _connectionSub;
  Timer? _readPollingTimer;
  bool _isInBackground = false;
  bool _observerAttached = false;

  Stream<List<flutter_blue.ScanResult>> get scanResults =>
      flutter_blue.FlutterBluePlus.scanResults;

  flutter_blue.BluetoothDevice? get connectedDevice =>
      connectedDeviceNotifier.value;
  bool get isConnected => connectedDeviceNotifier.value != null;

  Future<void> startScan() async {
    try {
      await flutter_blue.FlutterBluePlus.startScan(
        timeout: const Duration(seconds: 10),
      );
    } catch (e) {
      // Silently handle error
    }
  }

  Future<void> stopScan() async {
    try {
      await flutter_blue.FlutterBluePlus.stopScan();
    } catch (e) {
      // Silently handle error
    }
  }

  Future<void> connectToDevice(flutter_blue.BluetoothDevice device) async {
    if (connectedDevice?.remoteId == device.remoteId) {
      return;
    }

    if (connectedDevice != null) {
      await disconnectDevice(connectedDevice!);
    }

    isConnectingNotifier.value = true;

    try {
      _ensureLifecycleObserver();
      await device.connect(timeout: const Duration(seconds: 35));
      connectedDeviceNotifier.value = device;
      _listenConnectionState(device);
      await _subscribeToPulseCharacteristics(device);
      _startReadPolling();
    } on Exception {
      rethrow;
    } finally {
      isConnectingNotifier.value = false;
    }
  }

  Future<void> disconnectDevice(flutter_blue.BluetoothDevice device) async {
    try {
      _stopReadPolling();
      await _cancelCharacteristicSubscriptions();
      await _connectionSub?.cancel();
      _connectionSub = null;
      await device.disconnect();
    } finally {
      if (connectedDevice?.remoteId == device.remoteId) {
        connectedDeviceNotifier.value = null;
      }
      _readableCharacteristics.clear();
    }
  }

  Future<List<flutter_blue.BluetoothService>> getServices(
    flutter_blue.BluetoothDevice device,
  ) async {
    try {
      return await device.discoverServices();
    } catch (e) {
      // Silently handle error
      return [];
    }
  }

  Future<List<int>?> readCharacteristic(
    flutter_blue.BluetoothCharacteristic characteristic,
  ) async {
    try {
      return await characteristic.read();
    } catch (e) {
      // Silently handle error
      return null;
    }
  }

  Stream<List<int>> onCharacteristicReceived(
    flutter_blue.BluetoothCharacteristic characteristic,
  ) {
    return characteristic.onValueReceived;
  }

  Future<bool> isBluetoothAvailable() async {
    try {
      return await flutter_blue.FlutterBluePlus.isSupported;
    } catch (e) {
      return false;
    }
  }

  Stream<flutter_blue.BluetoothAdapterState> get adapterState =>
      flutter_blue.FlutterBluePlus.adapterState;

  void _listenConnectionState(flutter_blue.BluetoothDevice device) {
    _connectionSub?.cancel();
    _connectionSub = device.connectionState.listen((state) {
      if (state == flutter_blue.BluetoothConnectionState.disconnected &&
          connectedDevice?.remoteId == device.remoteId) {
        _stopReadPolling();
        _readableCharacteristics.clear();
        connectedDeviceNotifier.value = null;
      }
    });
  }

  Future<void> _subscribeToPulseCharacteristics(
    flutter_blue.BluetoothDevice device,
  ) async {
    await _cancelCharacteristicSubscriptions();
    _readableCharacteristics.clear();

    final services = await getServices(device);

    for (final service in services) {
      for (final characteristic in service.characteristics) {
        if (characteristic.properties.notify ||
            characteristic.properties.indicate) {
          try {
            await characteristic.setNotifyValue(true);
            final sub = characteristic.onValueReceived.listen((bytes) {
              _handleCharacteristicValue(bytes, source: 'ble_notify');
            });
            _characteristicSubscriptions.add(sub);
          } catch (_) {}
        }

        if (characteristic.properties.read) {
          _readableCharacteristics.add(characteristic);
          try {
            final bytes = await characteristic.read();
            _handleCharacteristicValue(bytes, source: 'ble_read');
          } catch (_) {}
        }
      }
    }
  }

  void _startReadPolling() {
    _stopReadPolling();
    if (_readableCharacteristics.isEmpty || connectedDevice == null) {
      return;
    }

    final interval = _isInBackground
        ? _backgroundReadInterval
        : _foregroundReadInterval;

    _readPollingTimer = Timer.periodic(interval, (_) async {
      await _pollReadableCharacteristics();
    });
  }

  void _stopReadPolling() {
    _readPollingTimer?.cancel();
    _readPollingTimer = null;
  }

  Future<void> _pollReadableCharacteristics() async {
    if (connectedDevice == null || _readableCharacteristics.isEmpty) {
      return;
    }

    for (final characteristic in _readableCharacteristics) {
      try {
        final bytes = await characteristic.read();
        _handleCharacteristicValue(bytes, source: 'ble_poll');
      } catch (_) {}
    }
  }

  void _ensureLifecycleObserver() {
    if (_observerAttached) {
      return;
    }
    final binding = WidgetsBinding.instance;
    binding.addObserver(this);
    _observerAttached = true;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _isInBackground =
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden;

    if (connectedDevice != null) {
      _startReadPolling();
    }
  }

  Future<void> _cancelCharacteristicSubscriptions() async {
    for (final sub in _characteristicSubscriptions) {
      await sub.cancel();
    }
    _characteristicSubscriptions.clear();
  }

  void _handleCharacteristicValue(List<int> bytes, {required String source}) {
    if (bytes.isEmpty) {
      return;
    }

    final parsed = _extractHeartRate(bytes);
    if (parsed == null || parsed <= 0 || parsed > 240) {
      return;
    }

    PulseMonitoringService.instance.ingestPulse(parsed, source: source);
  }

  int? _extractHeartRate(List<int> bytes) {
    final heartRateFromSpec = _extractHeartRateFromHeartRateMeasurement(bytes);
    if (heartRateFromSpec != null) {
      return heartRateFromSpec;
    }

    try {
      final jsonString = utf8.decode(bytes);
      final data = FitnessData.fromJson(
        jsonString,
        connectedDevice?.platformName ?? 'BLE',
      );
      if (data.heartRate > 0) {
        return data.heartRate;
      }
    } catch (_) {}

    if (bytes.length >= 2) {
      return bytes[1];
    }

    return null;
  }

  int? _extractHeartRateFromHeartRateMeasurement(List<int> bytes) {
    if (bytes.length < 2) {
      return null;
    }

    final flags = bytes[0];
    final isUint16 = (flags & 0x01) == 0x01;
    if (isUint16) {
      if (bytes.length < 3) {
        return null;
      }
      return bytes[1] | (bytes[2] << 8);
    }
    return bytes[1];
  }
}
