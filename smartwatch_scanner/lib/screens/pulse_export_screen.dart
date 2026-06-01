import 'dart:io';

import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../services/pulse_monitoring_service.dart';
import '../widgets/adaptive_app_bar_title.dart';

class PulseExportScreen extends StatefulWidget {
  const PulseExportScreen({super.key});

  @override
  State<PulseExportScreen> createState() => _PulseExportScreenState();
}

class _PulseExportScreenState extends State<PulseExportScreen> {
  final PulseMonitoringService _service = PulseMonitoringService.instance;
  String? _lastPath;
  bool _loading = true;
  bool _loadingSavedFiles = false;
  List<File> _savedFiles = [];

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    await _service.initialize();
    await _refreshSavedFiles();
    if (mounted) {
      setState(() => _loading = false);
    }
  }

  Future<void> _refreshSavedFiles() async {
    if (mounted) {
      setState(() => _loadingSavedFiles = true);
    }

    final files = await _service.listSavedExportFiles();
    if (mounted) {
      setState(() {
        _savedFiles = files;
        _loadingSavedFiles = false;
      });
    }
  }

  Future<void> _exportJson() async {
    final path = await _service.exportCurrentDayJson();
    if (mounted) {
      setState(() => _lastPath = path);
    }
    await _refreshSavedFiles();
    _showSnackBar('JSON сохранён: $path');
  }

  Future<void> _shareJson() async {
    final path = await _service.exportCurrentDayJson();
    if (mounted) {
      setState(() => _lastPath = path);
    }
    await _refreshSavedFiles();
    await _shareFile(path);
  }

  Future<void> _shareFile(String path) async {
    final file = File(path);
    if (!await file.exists()) {
      _showSnackBar('Файл не найден: $path');
      return;
    }

    final fileName = file.uri.pathSegments.isEmpty
        ? 'pulse_report.json'
        : file.uri.pathSegments.last;

    await Share.shareXFiles(
      [XFile(path, mimeType: 'application/json', name: fileName)],
      text: 'Пульс за день и оценка функционального состояния',
      subject: 'Functional state daily report',
    );
  }

  Future<void> _previewFile(String path) async {
    final content = await _service.readSavedJsonFile(path);
    if (!mounted) {
      return;
    }

    if (content.isEmpty) {
      _showSnackBar('Не удалось прочитать JSON-файл.');
      return;
    }

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Содержимое JSON',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: MediaQuery.of(context).size.height * 0.6,
                  child: SingleChildScrollView(
                    child: SelectableText(
                      content,
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _clearDayData() async {
    await _service.clearTodayReadings();
    _showSnackBar('Дневные данные очищены.');
    await _refreshSavedFiles();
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

    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const AdaptiveAppBarTitle('JSON и управление данными'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: colorScheme.tertiaryContainer,
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Text(
              'Храните историю пульса за день в JSON, делитесь отчётом и очищайте дневной буфер при необходимости.',
              style: TextStyle(height: 1.35),
            ),
          ),
          const SizedBox(height: 10),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Экспорт пульса за день',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: _exportJson,
                      icon: const Icon(Icons.upload_file),
                      label: const Text('Сохранить JSON за день'),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: _shareJson,
                      icon: const Icon(Icons.share),
                      label: const Text('Сохранить и поделиться JSON'),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: _clearDayData,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.red,
                      ),
                      icon: const Icon(Icons.delete_forever),
                      label: const Text('Очистить дневные данные'),
                    ),
                  ),
                  if (_lastPath != null) ...[
                    const SizedBox(height: 12),
                    const Text(
                      'Последний файл:',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 4),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.03),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: SelectableText(
                        _lastPath!,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.black54,
                        ),
                      ),
                    ),
                  ],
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
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Сохранённые JSON-отчёты',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      IconButton(
                        onPressed: _refreshSavedFiles,
                        icon: const Icon(Icons.refresh),
                        tooltip: 'Обновить список',
                      ),
                    ],
                  ),
                  if (_loadingSavedFiles)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (_savedFiles.isEmpty)
                    const Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: Text('Сохранённых JSON-файлов пока нет.'),
                    )
                  else
                    ..._savedFiles.map(_buildSavedFileTile),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSavedFileTile(File file) {
    final fileName = file.uri.pathSegments.isEmpty
        ? file.path
        : file.uri.pathSegments.last;

    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.description_outlined),
      title: Text(fileName),
      subtitle: Text(
        file.path,
        style: const TextStyle(fontSize: 11),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: Wrap(
        spacing: 2,
        children: [
          IconButton(
            tooltip: 'Открыть',
            icon: const Icon(Icons.visibility_outlined),
            onPressed: () => _previewFile(file.path),
          ),
          IconButton(
            tooltip: 'Поделиться',
            icon: const Icon(Icons.share_outlined),
            onPressed: () => _shareFile(file.path),
          ),
        ],
      ),
    );
  }
}
