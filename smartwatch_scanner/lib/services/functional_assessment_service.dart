import 'dart:math';

import '../models/pulse_reading.dart';
import '../models/user_profile.dart';

class PulseMetrics {
  final int count;
  final double average;
  final int median;
  final int min;
  final int max;
  final int outlierCount;
  final double outlierPercent;
  final double hrvSdnn;

  const PulseMetrics({
    required this.count,
    required this.average,
    required this.median,
    required this.min,
    required this.max,
    required this.outlierCount,
    required this.outlierPercent,
    required this.hrvSdnn,
  });

  Map<String, dynamic> toJson() => {
    'count': count,
    'average': average,
    'median': median,
    'min': min,
    'max': max,
    'outlierCount': outlierCount,
    'outlierPercent': outlierPercent,
    'hrvSdnn': hrvSdnn,
  };
}

class FunctionalAssessment {
  final int score;
  final String label;
  final String recommendation;

  const FunctionalAssessment({
    required this.score,
    required this.label,
    required this.recommendation,
  });

  Map<String, dynamic> toJson() => {
    'score': score,
    'label': label,
    'recommendation': recommendation,
  };
}

class FunctionalAssessmentService {
  PulseMetrics calculateMetrics(List<PulseReading> readings) {
    if (readings.isEmpty) {
      return const PulseMetrics(
        count: 0,
        average: 0,
        median: 0,
        min: 0,
        max: 0,
        outlierCount: 0,
        outlierPercent: 0,
        hrvSdnn: 0,
      );
    }

    final values = readings.map((item) => item.bpm).toList()..sort();
    final count = values.length;
    final average = values.reduce((a, b) => a + b) / count;
    final median = _median(values);
    final minValue = values.first;
    final maxValue = values.last;

    final q1 = _percentile(values, 0.25);
    final q3 = _percentile(values, 0.75);
    final iqr = q3 - q1;
    final lower = q1 - 1.5 * iqr;
    final upper = q3 + 1.5 * iqr;
    final outlierCount = values
        .where((item) => item < lower || item > upper)
        .length;
    final outlierPercent = (outlierCount / count) * 100;

    final hrvSdnn = _calculateHrvSdnn(readings);

    return PulseMetrics(
      count: count,
      average: average,
      median: median,
      min: minValue,
      max: maxValue,
      outlierCount: outlierCount,
      outlierPercent: outlierPercent,
      hrvSdnn: hrvSdnn,
    );
  }

  double _calculateHrvSdnn(List<PulseReading> readings) {
    final rrIntervals = readings
        .map((item) => item.bpm)
        .where((bpm) => bpm >= 35 && bpm <= 220)
        .map((bpm) => 60000 / bpm)
        .toList();

    if (rrIntervals.length < 2) {
      return 0;
    }

    final sortedRr = [...rrIntervals]..sort();
    final medianRr = sortedRr.length.isOdd
        ? sortedRr[sortedRr.length ~/ 2]
        : (sortedRr[(sortedRr.length ~/ 2) - 1] +
                  sortedRr[sortedRr.length ~/ 2]) /
              2;

    final denoised = rrIntervals
        .where((rr) => (rr - medianRr).abs() <= 250)
        .toList();

    if (denoised.length < 2) {
      return 0;
    }

    final sdnn = _stdDev(denoised);
    return sdnn.clamp(0, 160).toDouble();
  }

  FunctionalAssessment evaluate(PulseMetrics metrics, {UserProfile? profile}) {
    if (metrics.count == 0) {
      return const FunctionalAssessment(
        score: 0,
        label: 'Недостаточно данных',
        recommendation: 'Снимите хотя бы 5-10 значений пульса за день.',
      );
    }

    var score = 0;

    if (metrics.median >= 55 && metrics.median <= 90) {
      score += 35;
    } else if (metrics.median >= 45 && metrics.median <= 100) {
      score += 20;
    } else {
      score += 5;
    }

    final hrvRange = _targetHrvRange(profile);
    if (metrics.hrvSdnn >= hrvRange.$1 && metrics.hrvSdnn <= hrvRange.$2) {
      score += 35;
    } else if (metrics.hrvSdnn >= (hrvRange.$1 - 10) &&
        metrics.hrvSdnn <= (hrvRange.$2 + 20)) {
      score += 20;
    } else {
      score += 5;
    }

    if (metrics.outlierPercent < 10) {
      score += 20;
    } else if (metrics.outlierPercent < 20) {
      score += 10;
    }

    if (metrics.count >= 30) {
      score += 10;
    } else if (metrics.count >= 10) {
      score += 5;
    }

    score += _profileAdjustment(metrics: metrics, profile: profile);

    score = score.clamp(0, 100);

    if (score >= 80) {
      return const FunctionalAssessment(
        score: 80,
        label: 'Хорошее состояние',
        recommendation:
            'Показатели стабильны. Сохраняйте режим сна, активности и питьевой режим.',
      ).copyWith(score: score);
    }

    if (score >= 60) {
      return const FunctionalAssessment(
        score: 60,
        label: 'Удовлетворительное состояние',
        recommendation:
            'Есть умеренные отклонения. Добавьте прогулки, контроль стресса и повторите оценку завтра.',
      ).copyWith(score: score);
    }

    if (score >= 40) {
      return const FunctionalAssessment(
        score: 40,
        label: 'Требуется внимание',
        recommendation:
            'Отмечаются нестабильные метрики. Снизьте нагрузку и наблюдайте динамику 2-3 дня.',
      ).copyWith(score: score);
    }

    return const FunctionalAssessment(
      score: 20,
      label: 'Низкая устойчивость',
      recommendation:
          'Показатели выраженно нестабильны. Рекомендуется консультация специалиста.',
    ).copyWith(score: score);
  }

  int _profileAdjustment({
    required PulseMetrics metrics,
    required UserProfile? profile,
  }) {
    if (profile == null) {
      return 0;
    }

    var adjustment = 0;

    final bmi = _calculateBmi(profile);
    if (bmi != null) {
      if (bmi >= 18.5 && bmi <= 27.0) {
        adjustment += 6;
      } else if (bmi > 30 || bmi < 17) {
        adjustment -= 6;
      } else {
        adjustment -= 2;
      }
    }

    if (profile.smokes) {
      adjustment -= 4;
    }
    if (profile.alcohol) {
      adjustment -= 3;
    }
    if (profile.lowActivity) {
      adjustment -= 3;
    }

    if (profile.age >= 45 && metrics.outlierPercent < 12) {
      adjustment += 2;
    }
    if (profile.age < 30 && metrics.hrvSdnn >= 40) {
      adjustment += 2;
    }

    final normalizedGender = profile.gender.toLowerCase();
    if (normalizedGender.contains('жен')) {
      if (metrics.median >= 50 && metrics.median <= 95) {
        adjustment += 1;
      } else {
        adjustment -= 1;
      }
    } else if (normalizedGender.contains('муж')) {
      if (metrics.median >= 50 && metrics.median <= 90) {
        adjustment += 1;
      } else {
        adjustment -= 1;
      }
    }

    return adjustment.clamp(-12, 12);
  }

  (double, double) _targetHrvRange(UserProfile? profile) {
    if (profile == null) {
      return (30, 110);
    }

    final age = profile.age;
    if (age <= 0) {
      return (30, 110);
    }
    if (age < 30) {
      return (35, 120);
    }
    if (age < 45) {
      return (30, 110);
    }
    if (age < 60) {
      return (25, 95);
    }
    return (20, 85);
  }

  double? _calculateBmi(UserProfile profile) {
    if (profile.heightCm <= 0 || profile.weightKg <= 0) {
      return null;
    }

    final heightMeters = profile.heightCm / 100;
    return profile.weightKg / (heightMeters * heightMeters);
  }

  int _median(List<int> sortedValues) {
    final count = sortedValues.length;
    if (count.isOdd) {
      return sortedValues[count ~/ 2];
    }
    final left = sortedValues[(count ~/ 2) - 1];
    final right = sortedValues[count ~/ 2];
    return ((left + right) / 2).round();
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

  double _stdDev(List<double> values) {
    if (values.length < 2) {
      return 0;
    }

    final mean = values.reduce((a, b) => a + b) / values.length;
    final variance =
        values.map((item) => pow(item - mean, 2)).reduce((a, b) => a + b) /
        (values.length - 1);

    return sqrt(variance);
  }
}

extension on FunctionalAssessment {
  FunctionalAssessment copyWith({
    int? score,
    String? label,
    String? recommendation,
  }) {
    return FunctionalAssessment(
      score: score ?? this.score,
      label: label ?? this.label,
      recommendation: recommendation ?? this.recommendation,
    );
  }
}
