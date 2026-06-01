class PulseReading {
  final int bpm;
  final DateTime timestamp;
  final String source;

  const PulseReading({
    required this.bpm,
    required this.timestamp,
    required this.source,
  });

  Map<String, dynamic> toJson() => {
    'bpm': bpm,
    'timestamp': timestamp.toIso8601String(),
    'source': source,
  };

  factory PulseReading.fromJson(Map<String, dynamic> json) {
    return PulseReading(
      bpm: (json['bpm'] ?? 0) as int,
      timestamp:
          DateTime.tryParse((json['timestamp'] ?? '').toString()) ??
          DateTime.now(),
      source: (json['source'] ?? 'unknown') as String,
    );
  }
}
