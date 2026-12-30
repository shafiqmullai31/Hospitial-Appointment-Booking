import 'package:flutter/material.dart';

import '../../../core/widgets/widgets.dart';
import '../../../models/models.dart';

/// Pure aggregation, unit tested.
Map<String, int> countBy(Iterable<Appointment> items, String Function(Appointment) key) {
  final result = <String, int>{};
  for (final a in items) {
    result.update(key(a), (n) => n + 1, ifAbsent: () => 1);
  }
  return result;
}

double completionRate(List<Appointment> items) => items.isEmpty
    ? 0
    : items.where((a) => a.status == AppointmentStatus.completed).length / items.length;

String monthOf(Appointment a) => '${a.dayKey ~/ 10000}-${(a.dayKey ~/ 100 % 100).toString().padLeft(2, '0')}';

class ReportSection extends StatelessWidget {
  const ReportSection(this.title, this.counts, {super.key});
  final String title;
  final Map<String, int> counts;
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final entries = counts.entries.toList()..sort((a, b) => a.key.compareTo(b.key));
    final max = counts.values.fold(1, (a, b) => a > b ? a : b);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SectionTitle(title),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: entries.isEmpty
              ? Text('No data yet', style: TextStyle(color: scheme.onSurfaceVariant))
              : Column(children: [
                  for (var i = 0; i < entries.length; i++) ...[
                    if (i > 0) const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            entries[i].key,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${entries[i].value}',
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: scheme.primary),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: entries[i].value / max,
                        minHeight: 8,
                        backgroundColor: scheme.primary.withValues(alpha: 0.1),
                      ),
                    ),
                  ],
                ]),
        ),
      ),
    ]);
  }
}
