import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart' as flutter_blue;
import 'dart:async';

import '../services/bluetooth_service.dart';
import '../widgets/adaptive_app_bar_title.dart';
import 'pulse_capture_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const int _maxNearestDevices = 5;

  bool _isScanning = false;
  Timer? _scanTimer;
  final Duration _scanDuration = const Duration(seconds: 15);
  final BluetoothService _bluetoothService = BluetoothService.instance;

  @override
  void initState() {
    super.initState();
    _checkBluetoothStatus();
    _listenToScanState();
  }

  void _listenToScanState() {
    flutter_blue.FlutterBluePlus.isScanning.listen((state) {
      if (mounted) {
        setState(() => _isScanning = state);
        if (!state) {
          _scanTimer?.cancel();
        }
      }
    });
  }

  Future<void> _checkBluetoothStatus() async {
    try {
      final isAvailable = await flutter_blue.FlutterBluePlus.isSupported;
      if (!isAvailable) {
        _showSnackBar('Bluetooth недоступен на этом устройстве');
      }

      // Проверяем, включен ли Bluetooth
      final adapterState =
          await flutter_blue.FlutterBluePlus.adapterState.first;
      if (adapterState != flutter_blue.BluetoothAdapterState.on) {
        _showSnackBar('Bluetooth выключен. Пожалуйста, включите его.');
      }
    } catch (e) {
      _showSnackBar('Ошибка проверки Bluetooth: $e');
    }
  }

  Future<void> _startScan() async {
    try {
      // Проверяем разрешения перед сканированием
      await flutter_blue.FlutterBluePlus.startScan(
        timeout: _scanDuration,
        androidUsesFineLocation: true,
      );

      if (mounted) {
        setState(() => _isScanning = true);
        _showSnackBar('Сканирование начато...');
      }

      // Автоматически останавливаем сканирование через заданное время
      _scanTimer = Timer(_scanDuration, () {
        if (mounted) {
          _stopScan();
          _showSnackBar('Сканирование завершено');
        }
      });
    } catch (e) {
      _showSnackBar('Ошибка начала сканирования: $e');
      if (mounted) {
        setState(() => _isScanning = false);
      }
    }
  }

  Future<void> _stopScan() async {
    try {
      _scanTimer?.cancel();
      await flutter_blue.FlutterBluePlus.stopScan();
      if (mounted) {
        setState(() => _isScanning = false);
      }
    } catch (e) {
      _showSnackBar('Ошибка остановки сканирования: $e');
    }
  }

  void _showSnackBar(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), duration: const Duration(seconds: 2)),
    );
  }

  void _connectToDevice(flutter_blue.BluetoothDevice device) async {
    // Останавливаем сканирование перед подключением
    await _stopScan();

    try {
      await _bluetoothService.connectToDevice(device);
      if (!mounted) {
        return;
      }

      _showSnackBar(
        'Устройство подключено: ${device.platformName.isEmpty ? device.remoteId : device.platformName}',
      );

      Navigator.of(context).push(
        MaterialPageRoute(builder: (context) => const PulseCaptureScreen()),
      );
    } catch (e) {
      _showSnackBar('Ошибка подключения: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const AdaptiveAppBarTitle('Добавление устройства')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(24),
                    gradient: LinearGradient(
                      colors: [
                        colorScheme.primary,
                        colorScheme.primaryContainer,
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                  child: const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Поиск смарт-устройства',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      SizedBox(height: 6),
                      Text(
                        'Запустите сканирование, выберите найденное устройство и перейдите к чтению данных.',
                        style: TextStyle(color: Colors.white, height: 1.35),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Управление сканированием',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Показываются ближайшие устройства. После подключения откроется экран считывания пульса.',
                          style: TextStyle(
                            color: colorScheme.onSurface.withValues(
                              alpha: 0.75,
                            ),
                            height: 1.3,
                          ),
                        ),
                        const SizedBox(height: 12),
                        ElevatedButton.icon(
                          onPressed: _isScanning ? _stopScan : _startScan,
                          icon: Icon(_isScanning ? Icons.stop : Icons.search),
                          label: Text(
                            _isScanning
                                ? 'Остановить сканирование'
                                : 'Начать сканирование',
                          ),
                          style: ElevatedButton.styleFrom(
                            minimumSize: const Size(double.infinity, 48),
                            backgroundColor: _isScanning
                                ? colorScheme.error
                                : colorScheme.primary,
                            foregroundColor: colorScheme.onPrimary,
                          ),
                        ),
                        if (_isScanning) ...[
                          const SizedBox(height: 12),
                          LinearProgressIndicator(
                            borderRadius: BorderRadius.circular(8),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Поиск устройств в течение 15 секунд...',
                            style: TextStyle(
                              fontSize: 12,
                              color: colorScheme.onSurface.withValues(
                                alpha: 0.7,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: StreamBuilder<List<flutter_blue.ScanResult>>(
              stream: flutter_blue.FlutterBluePlus.scanResults,
              initialData: const [],
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting &&
                    !_isScanning) {
                  return Card(
                    margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    child: Center(
                      child: Text(
                        'Нажмите «Начать сканирование», чтобы добавить устройство',
                        style: TextStyle(
                          fontSize: 14,
                          color: colorScheme.onSurface.withValues(alpha: 0.8),
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  );
                }

                if (!snapshot.hasData || snapshot.data!.isEmpty) {
                  if (_isScanning) {
                    return Card(
                      margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const CircularProgressIndicator(),
                              const SizedBox(height: 16),
                              const Text(
                                'Поиск устройств...',
                                style: TextStyle(fontSize: 16),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Убедитесь, что браслет включен\nи находится в режиме сканирования',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: colorScheme.onSurface.withValues(
                                    alpha: 0.7,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  } else {
                    return Card(
                      margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      child: Center(
                        child: Text(
                          'Устройства не найдены.\nНажмите на кнопку сканирования',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 14,
                            color: colorScheme.onSurface.withValues(alpha: 0.8),
                          ),
                        ),
                      ),
                    );
                  }
                }

                final results = snapshot.data!;
                final uniqueResults = <String, flutter_blue.ScanResult>{};
                for (var result in results) {
                  uniqueResults[result.device.remoteId.toString()] = result;
                }
                final uniqueList = uniqueResults.values.toList()
                  ..sort((first, second) => second.rssi.compareTo(first.rssi));
                final nearestList = uniqueList
                    .take(_maxNearestDevices)
                    .toList();

                return Card(
                  margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                        child: const Row(
                          children: [
                            Text(
                              'Ближайшие устройства',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Divider(height: 1),
                      Expanded(
                        child: ListView.separated(
                          itemCount: nearestList.length,
                          separatorBuilder: (_, index) =>
                              const Divider(height: 1),
                          itemBuilder: (context, index) {
                            final result = nearestList[index];
                            final device = result.device;
                            final rssi = result.rssi;
                            final name = device.platformName.isEmpty
                                ? 'Unknown Device (${device.remoteId})'
                                : device.platformName;

                            final signalColor = rssi > -70
                                ? Colors.green
                                : rssi > -90
                                ? Colors.orange
                                : colorScheme.error;

                            return ListTile(
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 4,
                              ),
                              leading: Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  color: signalColor.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Icon(Icons.watch, color: signalColor),
                              ),
                              title: Text(
                                name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              subtitle: Text(
                                device.remoteId.toString(),
                                style: TextStyle(
                                  fontSize: 12,
                                  color: colorScheme.onSurface.withValues(
                                    alpha: 0.7,
                                  ),
                                ),
                              ),
                              trailing: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    '$rssi dBm',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: signalColor,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    index == 0 ? 'Самое близкое' : 'Подключить',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: colorScheme.primary,
                                    ),
                                  ),
                                ],
                              ),
                              onTap: () => _connectToDevice(device),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _scanTimer?.cancel();
    _stopScan();
    super.dispose();
  }
}
