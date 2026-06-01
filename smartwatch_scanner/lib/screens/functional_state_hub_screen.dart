import 'package:flutter/material.dart';

import '../widgets/adaptive_app_bar_title.dart';
import 'pulse_analytics_screen.dart';
import 'pulse_capture_screen.dart';
import 'pulse_export_screen.dart';

class FunctionalStateHubScreen extends StatelessWidget {
  const FunctionalStateHubScreen({
    super.key,
    required this.isDarkMode,
    required this.onToggleTheme,
  });

  final bool isDarkMode;
  final VoidCallback onToggleTheme;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const AdaptiveAppBarTitle('Оценка состояния'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: IconButton.filledTonal(
              onPressed: onToggleTheme,
              icon: Icon(isDarkMode ? Icons.light_mode : Icons.dark_mode),
              tooltip: isDarkMode ? 'Светлая тема' : 'Тёмная тема',
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              gradient: LinearGradient(
                colors: [colorScheme.primary, colorScheme.primaryContainer],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Ваш цифровой дневник здоровья',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                SizedBox(height: 6),
                Text(
                  'Заполняйте анкету, снимайте пульс, анализируйте метрики и выгружайте отчёты.',
                  style: TextStyle(color: Colors.white, height: 1.35),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          const SizedBox(height: 10),
          _FeatureCard(
            icon: Icons.favorite,
            title: '1) Считывание пульса',
            subtitle: 'Единоразовый замер и мониторинг в течение дня',
            onTap: () => _open(context, const PulseCaptureScreen()),
          ),
          _FeatureCard(
            icon: Icons.query_stats,
            title: '2) Метрики и оценка',
            subtitle: 'Медиана, выбросы, HRV и алгоритмическая оценка',
            onTap: () => _open(context, const PulseAnalyticsScreen()),
          ),
          _FeatureCard(
            icon: Icons.file_open,
            title: '3) JSON и управление данными',
            subtitle: 'Выгрузка, шаринг и очистка пульса за день',
            onTap: () => _open(context, const PulseExportScreen()),
          ),
        ],
      ),
    );
  }

  void _open(BuildContext context, Widget page) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
  }
}

class _FeatureCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _FeatureCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: colorScheme.primary.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: colorScheme.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    Text(subtitle, style: const TextStyle(height: 1.25)),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }
}
