import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/pulse_reading.dart';
import '../services/bluetooth_service.dart';
import '../services/pulse_monitoring_service.dart';
import '../widgets/adaptive_app_bar_title.dart';

class PulseCaptureScreen extends StatefulWidget {
  const PulseCaptureScreen({super.key});

  @override
  State<PulseCaptureScreen> createState() => _PulseCaptureScreenState();
}

class _PulseCaptureScreenState extends State<PulseCaptureScreen> {
  final PulseMonitoringService _service = PulseMonitoringService.instance;
  final BluetoothService _bluetoothService = BluetoothService.instance;
  final TextEditingController _singlePulseController = TextEditingController();
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    await _service.initialize();
    if (mounted) {
      setState(() => _loading = false);
    }
  }

  Future<void> _addSinglePulse() async {
    final bpm = int.tryParse(_singlePulseController.text.trim());
    if (bpm == null || bpm <= 0 || bpm > 240) {
      _showSnackBar('Введите пульс от 1 до 240.');
      return;
    }

    await _service.addSinglePulse(bpm);
    _singlePulseController.clear();
    if (mounted) {
      setState(() {});
    }
    _showSnackBar('Единоразовое измерение добавлено.');
  }

  Future<void> _addLatestBlePulse() async {
    final latest = _service.latestPulse;
    if (latest == null) {
      _showSnackBar('Нет данных с BLE. Сначала получите пульс со сканера.');
      return;
    }

    await _service.addSinglePulse(latest);
    if (mounted) {
      setState(() {});
    }
    _showSnackBar('Добавлен последний пульс с BLE: $latest bpm');
  }

  Future<void> _toggleDayMonitoring() async {
    if (_service.isContinuousMonitoring) {
      await _service.stopContinuousMonitoring();
      _showSnackBar('Мониторинг за день остановлен.');
    } else {
      await _service.startContinuousMonitoring();
      _showSnackBar('Мониторинг за день запущен (интервал 5 минут).');
    }

    if (mounted) {
      setState(() {});
    }
  }

  void _showSnackBar(String message) {
    if (!mounted) {
      return;
    }

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final readings = _service.todayReadings.reversed.take(30).toList();
    final latest = _service.latestPulse;
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const AdaptiveAppBarTitle('Считывание пульса')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ValueListenableBuilder(
            valueListenable: _bluetoothService.connectedDeviceNotifier,
            builder: (context, connectedDevice, _) {
              final isConnected = connectedDevice != null;
              final displayName = connectedDevice?.platformName;

              return Chip(
                avatar: Icon(
                  isConnected ? Icons.bluetooth_connected : Icons.bluetooth,
                  size: 18,
                ),
                label: Text(
                  isConnected
                      ? 'BLE: ${displayName == null || displayName.isEmpty ? connectedDevice.remoteId : displayName}'
                      : 'BLE: не подключено',
                ),
              );
            },
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              Chip(
                avatar: const Icon(Icons.favorite, size: 18),
                label: Text(
                  latest == null
                      ? 'Последний пульс: нет'
                      : 'Последний: $latest bpm',
                ),
              ),
              Chip(
                avatar: Icon(
                  _service.isContinuousMonitoring
                      ? Icons.play_circle
                      : Icons.pause_circle,
                  size: 18,
                ),
                label: Text(
                  _service.isContinuousMonitoring
                      ? 'Мониторинг: активен'
                      : 'Мониторинг: выкл',
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Единоразовое и фоновое считывание',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Можно добавить вручную, взять последнее BLE значение или запустить запись в течение дня.',
                    style: TextStyle(color: Colors.grey.shade700),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _singlePulseController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Единоразовое значение пульса (bpm)',
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton(
                          onPressed: _addSinglePulse,
                          child: const Text('Добавить пульс'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _addLatestBlePulse,
                          child: const Text('Взять из BLE'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: _toggleDayMonitoring,
                      icon: Icon(
                        _service.isContinuousMonitoring
                            ? Icons.stop_circle_outlined
                            : Icons.play_circle_fill,
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _service.isContinuousMonitoring
                            ? colorScheme.error
                            : colorScheme.primary,
                      ),
                      label: Text(
                        _service.isContinuousMonitoring
                            ? 'Остановить мониторинг дня'
                            : 'Запустить мониторинг дня',
                      ),
                    ),
                  ),
                ],
              ),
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
                    'Пульс за день (последние 30)',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 12),
                  if (readings.isEmpty)
                    const Text('Данные ещё не собраны.')
                  else
                    ...readings.map(_buildReadingTile),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReadingTile(PulseReading reading) {
    final time = DateFormat('HH:mm:ss').format(reading.timestamp);
    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.favorite, color: Colors.red),
      title: Text('${reading.bpm} bpm'),
      subtitle: Text('$time • ${reading.source}'),
    );
  }

  @override
  void dispose() {
    _singlePulseController.dispose();
    super.dispose();
  }
}
