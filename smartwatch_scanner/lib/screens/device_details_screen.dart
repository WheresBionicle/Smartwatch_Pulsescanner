import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart' as flutter_blue;
import '../models/fitness_data.dart';
import '../services/pulse_monitoring_service.dart';
import '../widgets/adaptive_app_bar_title.dart';
import '../widgets/fitness_data_card.dart';
import 'dart:async';
import 'dart:convert';

class DeviceDetailsScreen extends StatefulWidget {
  final flutter_blue.BluetoothDevice device;

  const DeviceDetailsScreen({super.key, required this.device});

  @override
  State<DeviceDetailsScreen> createState() => _DeviceDetailsScreenState();
}

class _DeviceDetailsScreenState extends State<DeviceDetailsScreen> {
  bool _isConnecting = false;
  bool _isConnected = false;
  bool _isReading = false;
  final List<FitnessData> _collectedData = [];
  final TextEditingController _jsonInputController = TextEditingController();
  List<flutter_blue.BluetoothService> _services = [];
  bool _isLoadingServices = false;
  Timer? _readTimer;
  int _readCount = 0;
  final int _maxReadCount = 10; // Максимум 10 попыток чтения

  @override
  void initState() {
    super.initState();
    _connectToDevice();
  }

  Future<void> _connectToDevice() async {
    setState(() => _isConnecting = true);
    try {
      await widget.device.connect(timeout: const Duration(seconds: 35));
      if (mounted) {
        setState(() {
          _isConnected = true;
          _isConnecting = false;
        });
      }
      _loadServices();
    } catch (e) {
      _showSnackBar('Ошибка подключения: $e');
      if (mounted) {
        setState(() => _isConnecting = false);
        Navigator.pop(context);
      }
    }
  }

  Future<void> _loadServices() async {
    if (!mounted) return;
    setState(() => _isLoadingServices = true);
    try {
      final services = await widget.device.discoverServices();
      if (mounted) {
        setState(() {
          _services = services;
          _isLoadingServices = false;
        });
      }
      // Автоматически пытаемся читать данные после загрузки сервисов
      _startAutoReading();
    } catch (e) {
      _showSnackBar('Ошибка загрузки сервисов: $e');
      if (mounted) {
        setState(() => _isLoadingServices = false);
      }
    }
  }

  void _startAutoReading() {
    setState(() {
      _isReading = true;
      _readCount = 0;
    });

    _readTimer?.cancel();
    _readTimer = Timer.periodic(Duration(seconds: 2), (_) async {
      if (_readCount >= _maxReadCount) {
        _readTimer?.cancel();
        if (mounted) {
          setState(() => _isReading = false);
        }
        _showSnackBar('Завершено сканирование');
        return;
      }

      _readCount++;
      await _readCharacteristicsData();
    });
  }

  void _stopAutoReading() {
    _readTimer?.cancel();
    setState(() => _isReading = false);
  }

  Future<void> _readCharacteristicsData() async {
    for (var service in _services) {
      for (var characteristic in service.characteristics) {
        try {
          if (characteristic.properties.read) {
            final value = await characteristic.read();

            // Пытаемся декодировать как JSON
            try {
              final jsonStr = utf8.decode(value);
              jsonDecode(jsonStr);

              final data = FitnessData.fromJson(
                jsonStr,
                widget.device.platformName,
              );
              if (mounted && data.heartRate > 0) {
                setState(() {
                  _collectedData.add(data);
                });
                PulseMonitoringService.instance.ingestPulse(
                  data.heartRate,
                  source: 'ble_auto_json',
                );
              }
            } catch (_) {
              // Попробуем распарсить как сырые данные
              if (value.isNotEmpty) {
                await _parseRawData(value, characteristic.uuid.toString());
              }
            }
          }

          if (characteristic.properties.notify) {
            try {
              await characteristic.setNotifyValue(true);

              characteristic.onValueReceived.listen((value) {
                if (value.isNotEmpty && mounted) {
                  _parseRawData(value, characteristic.uuid.toString());
                }
              });
            } catch (_) {}
          }
        } catch (_) {}
      }
    }
  }

  Future<void> _parseRawData(List<int> bytes, String uuid) async {
    try {
      // Общий формат для фитнес-браслетов
      Map<String, dynamic> parsedData = {
        'timestamp': DateTime.now().toIso8601String(),
        'raw_uuid': uuid,
        'raw_bytes': bytes.join(','),
      };

      // Попытаемся извлечь пульс (обычно второй байт)
      if (bytes.length >= 2) {
        parsedData['heartRate'] = bytes[1];
      }

      // Попытаемся извлечь шаги (обычно комбинация байтов)
      if (bytes.length >= 4) {
        parsedData['steps'] = (bytes[2] << 8) | bytes[3];
      }

      final jsonStr = jsonEncode(parsedData);
      final data = FitnessData.fromJson(jsonStr, widget.device.platformName);

      if (mounted && data.heartRate > 0) {
        setState(() {
          _collectedData.add(data);
        });
        PulseMonitoringService.instance.ingestPulse(
          data.heartRate,
          source: 'ble_raw',
        );
      }
    } catch (_) {}
  }

  Future<void> _disconnectDevice() async {
    try {
      _stopAutoReading();
      await widget.device.disconnect();
      if (mounted) {
        setState(() => _isConnected = false);
      }
    } catch (e) {
      _showSnackBar('Ошибка отключения: $e');
    }
  }

  void _showSnackBar(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  void _parseJsonFromInput() {
    final json = _jsonInputController.text.trim();
    if (json.isEmpty) {
      _showSnackBar('Пожалуйста, введите JSON данные');
      return;
    }

    try {
      final data = FitnessData.fromJson(json, widget.device.platformName);
      setState(() {
        _collectedData.add(data);
      });
      if (data.heartRate > 0) {
        PulseMonitoringService.instance.ingestPulse(
          data.heartRate,
          source: 'manual_json_input',
        );
      }
      _jsonInputController.clear();
      _showSnackBar('Данные успешно добавлены');
    } catch (e) {
      _showSnackBar('Ошибка парсинга JSON: $e');
    }
  }

  void _addMockData() {
    final mockData = {
      'heartRate': 75,
      'steps': 1250,
      'distance': 0.95,
      'calories': 145,
      'sleep': 420,
      'timestamp': DateTime.now().toIso8601String(),
    };

    final data = FitnessData.fromJson(
      jsonEncode(mockData),
      widget.device.platformName,
    );
    setState(() {
      _collectedData.add(data);
    });
    PulseMonitoringService.instance.ingestPulse(data.heartRate, source: 'mock');
    _showSnackBar('Тестовые данные добавлены');
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) {
          await _disconnectDevice();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: AdaptiveAppBarTitle(
            widget.device.platformName.isEmpty
                ? 'Unknown Device'
                : widget.device.platformName,
          ),
          backgroundColor: Theme.of(context).colorScheme.primary,
          elevation: 2,
          actions: [
            if (_isConnected)
              Center(
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Row(
                    children: [
                      Icon(
                        Icons.bluetooth_connected,
                        color: Theme.of(context).colorScheme.onPrimary,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Connected',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
        body: _isConnecting
            ? const Center(child: CircularProgressIndicator())
            : SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Информация об устройстве
                    Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Device Info',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 12),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  const Text(
                                    'ID:',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  Text(
                                    widget.device.remoteId.toString(),
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  const Text(
                                    'Status:',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  Text(
                                    _isConnected
                                        ? '✅ Connected'
                                        : '❌ Not Connected',
                                    style: TextStyle(
                                      color: _isConnected
                                          ? Colors.green
                                          : Colors.red,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),

                    // Автоматическое сканирование
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16.0),
                      child: Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Auto Reading',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 12),
                              if (_isReading)
                                Column(
                                  children: [
                                    LinearProgressIndicator(
                                      value: _readCount / _maxReadCount,
                                      minHeight: 8,
                                    ),
                                    const SizedBox(height: 12),
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          'Reading data... ($_readCount/$_maxReadCount)',
                                          style: const TextStyle(fontSize: 12),
                                        ),
                                        ElevatedButton(
                                          onPressed: _stopAutoReading,
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: Colors.red,
                                          ),
                                          child: const Text(
                                            'Stop',
                                            style: TextStyle(
                                              color: Colors.white,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                )
                              else
                                ElevatedButton.icon(
                                  onPressed: _startAutoReading,
                                  icon: const Icon(Icons.play_arrow),
                                  label: const Text('Start Reading'),
                                  style: ElevatedButton.styleFrom(
                                    minimumSize: const Size(
                                      double.infinity,
                                      40,
                                    ),
                                    backgroundColor: Colors.green,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Ручной ввод JSON
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16.0),
                      child: Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Manual Entry',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 12),
                              TextField(
                                controller: _jsonInputController,
                                maxLines: 4,
                                decoration: InputDecoration(
                                  hintText: '{"heartRate": 72, "steps": 1000}',
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(
                                    child: ElevatedButton(
                                      onPressed: _parseJsonFromInput,
                                      child: const Text('Add'),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  ElevatedButton(
                                    onPressed: _addMockData,
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.green,
                                    ),
                                    child: const Text('Mock Data'),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Divider(),

                    // Available Services
                    if (_isLoadingServices)
                      const Padding(
                        padding: EdgeInsets.all(16.0),
                        child: CircularProgressIndicator(),
                      )
                    else if (_services.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Available Services',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 12),
                            ..._buildServicesList(),
                          ],
                        ),
                      ),

                    const Divider(),

                    // Собранные данные
                    Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'Collected Data',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              if (_collectedData.isNotEmpty)
                                ElevatedButton(
                                  onPressed: () =>
                                      setState(() => _collectedData.clear()),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.red,
                                  ),
                                  child: const Text(
                                    'Clear All',
                                    style: TextStyle(color: Colors.white),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          if (_collectedData.isEmpty)
                            const Center(
                              child: Padding(
                                padding: EdgeInsets.all(16.0),
                                child: Text(
                                  'No data collected yet\nStart reading to get fitness data',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(color: Colors.grey),
                                ),
                              ),
                            )
                          else
                            ..._collectedData.asMap().entries.map(
                              (entry) => FitnessDataCard(
                                data: entry.value,
                                onDelete: () {
                                  setState(
                                    () => _collectedData.removeAt(entry.key),
                                  );
                                },
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }

  List<Widget> _buildServicesList() {
    return _services.map((service) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 8.0),
        child: ExpansionTile(
          title: Text('Service: ${service.uuid}'),
          children: [
            ...(service.characteristics).map((char) {
              return ListTile(
                title: Text('Characteristic: ${char.uuid}'),
                subtitle: Text(
                  'Read: ${char.properties.read}, '
                  'Write: ${char.properties.write}, '
                  'Notify: ${char.properties.notify}',
                ),
              );
            }),
          ],
        ),
      );
    }).toList();
  }

  @override
  void dispose() {
    _readTimer?.cancel();
    _jsonInputController.dispose();
    _disconnectDevice();
    super.dispose();
  }
}
