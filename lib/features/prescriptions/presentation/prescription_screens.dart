import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/formatters.dart';
import '../../../core/widgets/widgets.dart';
import '../../../models/models.dart';
import '../../../providers/providers.dart';

final prescriptionProvider = StreamProvider.autoDispose.family<Prescription?, String>((ref, id) => ref
    .watch(firestoreProvider)
    .col('prescriptions')
    .doc(id)
    .snapshots()
    .map((d) => d.exists ? Prescription.fromDoc(d) : null));

/// Patient: own records. Doctor: records this doctor wrote for one patient.
final historyProvider = StreamProvider.autoDispose.family<List<Prescription>, String>((ref, patientId) {
  final me = ref.watch(meProvider);
  var q = ref.watch(firestoreProvider).col('prescriptions').where('patientId', isEqualTo: patientId);
  if (me.role == UserRole.doctor) {
    q = q.where('doctorId', isEqualTo: me.uid).where('hospitalId', isEqualTo: me.hospitalId);
  }
  return q.snapshots().map((s) => s.docs.map(Prescription.fromDoc).toList()..sort((a, b) => b.dayKey.compareTo(a.dayKey)));
});

class PrescriptionView extends StatelessWidget {
  const PrescriptionView(this.p, {super.key});
  final Prescription p;
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        InfoRow('Doctor', p.doctorName),
        InfoRow('Hospital', p.hospitalName),
        InfoRow('Branch', p.branchName),
        InfoRow('Consulted on', formatDayKey(p.dayKey)),
        InfoRow('Diagnosis', p.diagnosis),
        const SectionTitle('Medicines'),
        if (p.medicines.isEmpty) const Text('No medicines prescribed'),
        for (final m in p.medicines)
          Card(
              child: ListTile(
                  leading: const Icon(Icons.medication),
                  title: Text('${m.name}  ${m.dosage}'),
                  subtitle: Text(m.instructions))),
        InfoRow('Dosage advice', p.dosageInstructions),
        InfoRow('Doctor notes', p.doctorNotes),
        InfoRow('Follow-up', p.followUpDate),
      ]);
}

class PrescriptionDetailsScreen extends ConsumerWidget {
  const PrescriptionDetailsScreen(this.appointmentId, {super.key});
  final String appointmentId;
  @override
  Widget build(BuildContext context, WidgetRef ref) => AppPage(title: 'Prescription', children: [
        AsyncView(ref.watch(prescriptionProvider(appointmentId)),
            builder: (p) => p == null ? const EmptyStateWidget('No prescription') : PrescriptionView(p)),
      ]);
}

class PatientMedicalHistoryScreen extends ConsumerWidget {
  const PatientMedicalHistoryScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => AppPage(title: 'Medical history', children: [
        AsyncView(ref.watch(historyProvider(ref.watch(meProvider).uid)), builder: (items) {
          if (items.isEmpty) return const EmptyStateWidget('No consultation records yet');
          return Column(children: [
            for (final p in items)
              Card(
                  child: ListTile(
                title: Text(p.diagnosis),
                subtitle: Text('${formatDayKey(p.dayKey)}\n${p.doctorName}, ${p.hospitalName}'),
                isThreeLine: true,
                onTap: () => context.push('/prescription/${p.id}'),
              )),
          ]);
        }),
      ]);
}
