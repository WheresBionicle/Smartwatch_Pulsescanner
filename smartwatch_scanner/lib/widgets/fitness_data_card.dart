import 'package:flutter/material.dart';
import '../models/fitness_data.dart';
import 'dart:convert';

class FitnessDataCard extends StatelessWidget {
  final FitnessData data;
  final VoidCallback? onDelete;

  const FitnessDataCard({super.key, required this.data, this.onDelete});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Card(
      elevation: 2,
      margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
      child: Column(
        children: [
          Container(
            color: colorScheme.primary,
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  data.deviceName,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                if (onDelete != null)
                  IconButton(
                    icon: const Icon(Icons.delete, color: Colors.white),
                    onPressed: onDelete,
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              children: [
                _buildDataRow(
                  context,
                  '❤️ Heart Rate',
                  '${data.heartRate} bpm',
                ),
                _buildDataRow(context, '👣 Steps', '${data.steps}'),
                _buildDataRow(
                  context,
                  '📍 Distance',
                  '${data.distance.toStringAsFixed(2)} km',
                ),
                _buildDataRow(context, '🔥 Calories', '${data.calories} kcal'),
                _buildDataRow(context, '😴 Sleep', '${data.sleep} min'),
                _buildDataRow(
                  context,
                  '⏰ Time',
                  data.timestamp.toLocal().toString().split('.')[0],
                ),
              ],
            ),
          ),
          if (data.rawData.isNotEmpty)
            ExpansionTile(
              title: const Text('Raw Data (JSON)'),
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  color: Colors.grey[100],
                  child: SelectableText(
                    _formatJson(data.rawData),
                    style: const TextStyle(fontFamily: 'Courier', fontSize: 12),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildDataRow(BuildContext context, String label, String value) {
    final colorScheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: colorScheme.primary,
            ),
          ),
        ],
      ),
    );
  }

  String _formatJson(Map<String, dynamic> json) {
    const encoder = JsonEncoder.withIndent('  ');
    return encoder.convert(json);
  }
}
