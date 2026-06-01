import 'package:flutter/material.dart';
import 'dart:math' as math;

import '../models/pulse_reading.dart';
import '../services/functional_assessment_service.dart';
import '../services/pulse_monitoring_service.dart';
import '../widgets/adaptive_app_bar_title.dart';

enum AnalyticsChartType { dayPulse, outliers, variability }

class PulseAnalyticsScreen extends StatefulWidget {
  const PulseAnalyticsScreen({super.key});

  @override
  State<PulseAnalyticsScreen> createState() => _PulseAnalyticsScreenState();
}

class _PulseAnalyticsScreenState extends State<PulseAnalyticsScreen> {
  final PulseMonitoringService _service = PulseMonitoringService.instance;
  FunctionalAssessment? _latestAssessment;
  bool _loading = true;
  AnalyticsChartType _selectedChart = AnalyticsChartType.dayPulse;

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

  void _runAssessment() {
    setState(() {
      _latestAssessment = _service.evaluateCurrentState();
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final metrics = _service.currentMetrics;
    final readings = _service.todayReadings;
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const AdaptiveAppBarTitle('Метрики и оценка состояния'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: colorScheme.secondaryContainer,
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Text(
              'Здесь рассчитываются агрегаты за текущий день: медиана, выбросы и вариабельность ритма.',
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
                    'Метрики за день',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 12),
                  _buildMetricRow('Количество измерений', '${metrics.count}'),
                  _buildMetricRow(
                    'Средний пульс',
                    '${metrics.average.toStringAsFixed(1)} bpm',
                  ),
                  _buildMetricRow('Медианный пульс', '${metrics.median} bpm'),
                  _buildMetricRow(
                    'Минимум / максимум',
                    '${metrics.min} / ${metrics.max} bpm',
                  ),
                  _buildMetricRow(
                    'Выбросы',
                    '${metrics.outlierCount} (${metrics.outlierPercent.toStringAsFixed(1)}%)',
                  ),
                  _buildMetricRow(
                    'Вариабельность HRV (SDNN)',
                    '${metrics.hrvSdnn.toStringAsFixed(1)} ms',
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
                    'Визуализация за день',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Выберите тип графика для анализа динамики пульса.',
                    style: TextStyle(
                      color: colorScheme.onSurface.withValues(alpha: 0.72),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ChoiceChip(
                        label: const Text('Пульс за день'),
                        selected: _selectedChart == AnalyticsChartType.dayPulse,
                        onSelected: (_) {
                          setState(() {
                            _selectedChart = AnalyticsChartType.dayPulse;
                          });
                        },
                      ),
                      ChoiceChip(
                        label: const Text('Выбросы'),
                        selected: _selectedChart == AnalyticsChartType.outliers,
                        onSelected: (_) {
                          setState(() {
                            _selectedChart = AnalyticsChartType.outliers;
                          });
                        },
                      ),
                      ChoiceChip(
                        label: const Text('Вариабельность'),
                        selected:
                            _selectedChart == AnalyticsChartType.variability,
                        onSelected: (_) {
                          setState(() {
                            _selectedChart = AnalyticsChartType.variability;
                          });
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  _buildSelectedChart(readings, metrics, colorScheme),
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
                    'Алгоритмическая оценка',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: _runAssessment,
                      icon: const Icon(Icons.psychology),
                      label: const Text('Оценить состояние'),
                    ),
                  ),
                  if (_latestAssessment != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: colorScheme.primary.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.insights),
                          const SizedBox(width: 8),
                          Text(
                            'Оценка: ${_latestAssessment!.score}/100',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    _buildMetricRow('Статус', _latestAssessment!.label),
                    const SizedBox(height: 8),
                    Text(
                      _latestAssessment!.recommendation,
                      style: const TextStyle(color: Colors.black87),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMetricRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label),
          Text(value, style: const TextStyle(fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Widget _buildSelectedChart(
    List<PulseReading> readings,
    PulseMetrics metrics,
    ColorScheme colorScheme,
  ) {
    if (readings.isEmpty) {
      return Container(
        height: 220,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Text('Нет данных для построения графика.'),
      );
    }

    switch (_selectedChart) {
      case AnalyticsChartType.dayPulse:
        return _buildPulseDayChart(readings, colorScheme);
      case AnalyticsChartType.outliers:
        return _buildOutliersChart(readings, metrics, colorScheme);
      case AnalyticsChartType.variability:
        return _buildVariabilityChart(readings, metrics, colorScheme);
    }
  }

  Widget _buildPulseDayChart(
    List<PulseReading> readings,
    ColorScheme colorScheme,
  ) {
    final values = readings.map((item) => item.bpm.toDouble()).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 220,
          child: CustomPaint(
            painter: _LineChartPainter(
              values: values,
              lineColor: colorScheme.primary,
              fillColor: colorScheme.primary.withValues(alpha: 0.12),
            ),
            child: const SizedBox.expand(),
          ),
        ),
        const SizedBox(height: 8),
        _buildMetricRow(
          'Диапазон',
          '${values.reduce(math.min).round()} - ${values.reduce(math.max).round()} bpm',
        ),
      ],
    );
  }

  Widget _buildOutliersChart(
    List<PulseReading> readings,
    PulseMetrics metrics,
    ColorScheme colorScheme,
  ) {
    final values = readings.map((item) => item.bpm).toList();
    final sorted = [...values]..sort();
    final bounds = _calculateOutlierBounds(sorted);
    final lower = bounds.$1;
    final upper = bounds.$2;

    final normalCount = values
        .where((value) => value >= lower && value <= upper)
        .length;
    final outlierCount = values.length - normalCount;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 220,
          child: CustomPaint(
            painter: _OutlierBarChartPainter(
              normalCount: normalCount,
              outlierCount: outlierCount,
              normalColor: colorScheme.primary,
              outlierColor: colorScheme.error,
            ),
            child: const SizedBox.expand(),
          ),
        ),
        const SizedBox(height: 8),
        _buildMetricRow(
          'Границы IQR',
          '${lower.toStringAsFixed(1)} - ${upper.toStringAsFixed(1)} bpm',
        ),
        _buildMetricRow(
          'Доля выбросов',
          '${metrics.outlierPercent.toStringAsFixed(1)}%',
        ),
      ],
    );
  }

  Widget _buildVariabilityChart(
    List<PulseReading> readings,
    PulseMetrics metrics,
    ColorScheme colorScheme,
  ) {
    final rrIntervals = readings
        .where((item) => item.bpm > 0)
        .map((item) => 60000 / item.bpm)
        .toList();

    final hrvStatus = _resolveHrvStatus(metrics.hrvSdnn);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 220,
          child: CustomPaint(
            painter: _LineChartPainter(
              values: rrIntervals,
              lineColor: colorScheme.tertiary,
              fillColor: colorScheme.tertiary.withValues(alpha: 0.14),
            ),
            child: const SizedBox.expand(),
          ),
        ),
        const SizedBox(height: 8),
        _buildMetricRow(
          'Средний RR',
          '${_average(rrIntervals).toStringAsFixed(1)} ms',
        ),
        _buildMetricRow(
          'SDNN (HRV)',
          '${metrics.hrvSdnn.toStringAsFixed(1)} ms',
        ),
        const SizedBox(height: 10),
        _buildHrvStatusCard(hrvStatus, colorScheme),
        const SizedBox(height: 10),
        _buildHrvZoneBar(metrics.hrvSdnn, colorScheme),
      ],
    );
  }

  _HrvStatus _resolveHrvStatus(double sdnn) {
    if (sdnn < 20) {
      return const _HrvStatus(
        label: 'Низкая вариабельность',
        interpretation: 'Ниже нормы: восстановление и стресс-резерв снижены.',
        normHint: 'Нормальный диапазон: 30–110 ms (для большинства взрослых).',
        color: Colors.red,
      );
    }
    if (sdnn < 30) {
      return const _HrvStatus(
        label: 'Погранично низкая',
        interpretation:
            'Ниже желаемого уровня, стоит снизить нагрузку и улучшить сон.',
        normHint: 'Нормальный диапазон: 30–110 ms.',
        color: Colors.orange,
      );
    }
    if (sdnn <= 110) {
      return const _HrvStatus(
        label: 'Норма',
        interpretation:
            'Хорошая вариабельность: адаптация и восстановление в норме.',
        normHint: 'Текущий SDNN попадает в референсный диапазон.',
        color: Colors.green,
      );
    }
    if (sdnn <= 140) {
      return const _HrvStatus(
        label: 'Погранично высокая',
        interpretation:
            'Выше типичного диапазона, оцените тренд за несколько дней.',
        normHint: 'Нормальный диапазон: 30–110 ms.',
        color: Colors.orange,
      );
    }

    return const _HrvStatus(
      label: 'Сильно повышена',
      interpretation: 'Сильно выше нормы, возможна нестабильность измерений.',
      normHint: 'Проверьте динамику и качество BLE-данных.',
      color: Colors.red,
    );
  }

  Widget _buildHrvStatusCard(_HrvStatus status, ColorScheme colorScheme) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: status.color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: status.color.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.insights, color: status.color),
              const SizedBox(width: 8),
              Text(
                status.label,
                style: TextStyle(
                  color: status.color,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(status.interpretation, style: const TextStyle(height: 1.3)),
          const SizedBox(height: 4),
          Text(
            status.normHint,
            style: TextStyle(
              color: colorScheme.onSurface.withValues(alpha: 0.75),
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHrvZoneBar(double sdnn, ColorScheme colorScheme) {
    const maxDisplayValue = 160.0;
    final clamped = sdnn.clamp(0, maxDisplayValue);
    final marker = clamped / maxDisplayValue;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Шкала SDNN: низко / норма / высоко',
          style: TextStyle(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final markerLeft = (width * marker).clamp(0, width);

            return Stack(
              clipBehavior: Clip.none,
              children: [
                Row(
                  children: [
                    Expanded(
                      flex: 30,
                      child: Container(
                        height: 14,
                        decoration: const BoxDecoration(
                          color: Color(0xFFE74C3C),
                          borderRadius: BorderRadius.only(
                            topLeft: Radius.circular(8),
                            bottomLeft: Radius.circular(8),
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 80,
                      child: Container(height: 14, color: Color(0xFF2ECC71)),
                    ),
                    Expanded(
                      flex: 50,
                      child: Container(
                        height: 14,
                        decoration: const BoxDecoration(
                          color: Color(0xFFF39C12),
                          borderRadius: BorderRadius.only(
                            topRight: Radius.circular(8),
                            bottomRight: Radius.circular(8),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                Positioned(
                  left: markerLeft - 8,
                  top: -6,
                  child: Icon(
                    Icons.arrow_drop_down,
                    size: 22,
                    color: colorScheme.onSurface,
                  ),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 8),
        const Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [Text('0'), Text('30'), Text('110'), Text('160+')],
        ),
        const SizedBox(height: 4),
        Text(
          'Норма SDNN: 30–110 ms',
          style: TextStyle(
            fontSize: 12,
            color: colorScheme.onSurface.withValues(alpha: 0.75),
          ),
        ),
      ],
    );
  }

  (double, double) _calculateOutlierBounds(List<int> sortedValues) {
    if (sortedValues.isEmpty) {
      return (0, 0);
    }
    final q1 = _percentile(sortedValues, 0.25);
    final q3 = _percentile(sortedValues, 0.75);
    final iqr = q3 - q1;
    return (q1 - 1.5 * iqr, q3 + 1.5 * iqr);
  }

  double _percentile(List<int> sortedValues, double percentile) {
    if (sortedValues.isEmpty) {
      return 0;
    }

    final index = (sortedValues.length - 1) * percentile;
    final lower = index.floor();
    final upper = index.ceil();

    if (lower == upper) {
      return sortedValues[lower].toDouble();
    }

    final ratio = index - lower;
    return sortedValues[lower] * (1 - ratio) + sortedValues[upper] * ratio;
  }

  double _average(List<double> values) {
    if (values.isEmpty) {
      return 0;
    }
    return values.reduce((a, b) => a + b) / values.length;
  }
}

class _HrvStatus {
  final String label;
  final String interpretation;
  final String normHint;
  final Color color;

  const _HrvStatus({
    required this.label,
    required this.interpretation,
    required this.normHint,
    required this.color,
  });
}

class _LineChartPainter extends CustomPainter {
  final List<double> values;
  final Color lineColor;
  final Color fillColor;

  _LineChartPainter({
    required this.values,
    required this.lineColor,
    required this.fillColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final background = Paint()
      ..color = Colors.grey.withValues(alpha: 0.08)
      ..style = PaintingStyle.fill;
    final radius = const Radius.circular(16);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, radius),
      background,
    );

    if (values.length < 2) {
      return;
    }

    final minValue = values.reduce(math.min);
    final maxValue = values.reduce(math.max);
    final valueRange = (maxValue - minValue).abs() < 0.001
        ? 1.0
        : (maxValue - minValue);

    final horizontalPadding = 12.0;
    final verticalPadding = 12.0;
    final chartWidth = size.width - horizontalPadding * 2;
    final chartHeight = size.height - verticalPadding * 2;

    final points = <Offset>[];
    for (var index = 0; index < values.length; index++) {
      final dx = horizontalPadding + chartWidth * (index / (values.length - 1));
      final normalized = (values[index] - minValue) / valueRange;
      final dy = verticalPadding + chartHeight * (1 - normalized);
      points.add(Offset(dx, dy));
    }

    final linePath = Path()..moveTo(points.first.dx, points.first.dy);
    for (final point in points.skip(1)) {
      linePath.lineTo(point.dx, point.dy);
    }

    final fillPath = Path.from(linePath)
      ..lineTo(points.last.dx, size.height - verticalPadding)
      ..lineTo(points.first.dx, size.height - verticalPadding)
      ..close();

    canvas.drawPath(
      fillPath,
      Paint()
        ..color = fillColor
        ..style = PaintingStyle.fill,
    );

    canvas.drawPath(
      linePath,
      Paint()
        ..color = lineColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(covariant _LineChartPainter oldDelegate) {
    return oldDelegate.values != values ||
        oldDelegate.lineColor != lineColor ||
        oldDelegate.fillColor != fillColor;
  }
}

class _OutlierBarChartPainter extends CustomPainter {
  final int normalCount;
  final int outlierCount;
  final Color normalColor;
  final Color outlierColor;

  _OutlierBarChartPainter({
    required this.normalCount,
    required this.outlierCount,
    required this.normalColor,
    required this.outlierColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final background = Paint()
      ..color = Colors.grey.withValues(alpha: 0.08)
      ..style = PaintingStyle.fill;
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(16)),
      background,
    );

    final total = math.max(1, normalCount + outlierCount);
    final chartBottom = size.height - 24;
    final chartTop = 18.0;
    final chartHeight = chartBottom - chartTop;

    final normalHeight = chartHeight * (normalCount / total);
    final outlierHeight = chartHeight * (outlierCount / total);

    final barWidth = math.min(70.0, size.width * 0.22);
    final gap = size.width * 0.2;
    final firstLeft = (size.width - (barWidth * 2 + gap)) / 2;
    final secondLeft = firstLeft + barWidth + gap;

    final normalRect = Rect.fromLTWH(
      firstLeft,
      chartBottom - normalHeight,
      barWidth,
      normalHeight,
    );
    final outlierRect = Rect.fromLTWH(
      secondLeft,
      chartBottom - outlierHeight,
      barWidth,
      outlierHeight,
    );

    final normalPaint = Paint()..color = normalColor;
    final outlierPaint = Paint()..color = outlierColor;

    canvas.drawRRect(
      RRect.fromRectAndRadius(normalRect, const Radius.circular(10)),
      normalPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(outlierRect, const Radius.circular(10)),
      outlierPaint,
    );

    _drawLabel(
      canvas,
      Offset(normalRect.center.dx, chartBottom + 6),
      'Норма: $normalCount',
      normalColor,
    );
    _drawLabel(
      canvas,
      Offset(outlierRect.center.dx, chartBottom + 6),
      'Выбросы: $outlierCount',
      outlierColor,
    );
  }

  void _drawLabel(Canvas canvas, Offset center, String text, Color color) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    painter.paint(canvas, Offset(center.dx - painter.width / 2, center.dy));
  }

  @override
  bool shouldRepaint(covariant _OutlierBarChartPainter oldDelegate) {
    return oldDelegate.normalCount != normalCount ||
        oldDelegate.outlierCount != outlierCount ||
        oldDelegate.normalColor != normalColor ||
        oldDelegate.outlierColor != outlierColor;
  }
}
