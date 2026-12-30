import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/formatters.dart';
import '../../../core/widgets/form_page.dart';
import '../../../core/widgets/widgets.dart';
import '../../../models/models.dart';
import '../../../providers/providers.dart';
import '../../appointments/domain/booking_rules.dart';
import '../../appointments/presentation/appointment_screens.dart';
import '../../hospital_admin/presentation/manage_screens.dart';
import '../../hospitals/presentation/cards.dart';
import '../../notifications/presentation/notification_screen.dart';
import '../../prescriptions/presentation/prescription_screens.dart';

typedef ConsultationDraft = ({String diagnosis, String notes});

class DoctorDashboard extends ConsumerWidget {
  const DoctorDashboard({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(meProvider);
    final today = dayKeyOf(DateTime.now());
    return AppPage(
      title: me.name,
      actions: [
        const NotificationButton(),
        IconButton(tooltip: 'Account', onPressed: () => context.push('/profile'), icon: const Icon(Icons.settings)),
      ],
      children: [
        AsyncView(ref.watch(doctorProvider(me.uid)), builder: (d) {
          if (d == null) return const SizedBox.shrink();
          return Card(
            child: SwitchListTile(
              secondary: Icon(d.isOnDuty ? Icons.check_circle : Icons.pause_circle,
                  color: d.isOnDuty ? Colors.teal : Colors.blueGrey),
              title: Text(d.isOnDuty ? 'In duty' : 'Off duty'),
              subtitle: Text(d.isOnDuty
                  ? 'Patients can see your slots and book appointments.'
                  : 'New bookings are paused until you switch back on duty.'),
              value: d.isOnDuty,
              onChanged: (v) => runAction(
                context,
                () => ref.read(catalogProvider).setDoctorDuty(me.uid, v),
                success: v ? 'You are now in duty' : 'You are now off duty',
              ),
            ),
          );
        }),
        AsyncView(ref.watch(appointmentsProvider), builder: (list) {
          final todays = list.where((a) => a.dayKey == today && a.isOpen).toList().reversed.toList();
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Wrap(spacing: 8, children: [
              DashboardStatCard('Today', '${todays.length}', Icons.today),
              DashboardStatCard(
                  'Pending', '${list.where((a) => a.status == AppointmentStatus.pending).length}', Icons.hourglass_top),
              DashboardStatCard(
                  'Completed', '${list.where((a) => a.status == AppointmentStatus.completed).length}', Icons.done_all),
            ]),
            NavTile('All appointments', Icons.event, () => context.push('/doctor/appointments')),
            NavTile('My schedule', Icons.schedule, () => context.push('/doctor/schedule')),
            NavTile('My doctor profile', Icons.badge, () => context.push('/doctor/profile')),
            const SectionTitle("Today's appointments"),
            if (todays.isEmpty) const EmptyStateWidget('No appointments today'),
            for (final a in todays)
              AppointmentCard(a, showPatient: true, onTap: () => context.push('/doctor/appointment/${a.id}')),
          ]);
        }),
      ],
    );
  }
}

class DoctorProfileScreen extends ConsumerWidget {
  const DoctorProfileScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(meProvider);
    final branches = ref.watch(branchesProvider(me.hospitalId)).value ?? [];
    return AppPage(title: 'Doctor profile', children: [
      AsyncView(ref.watch(doctorProvider(me.uid)), builder: (d) {
        if (d == null) return const EmptyStateWidget('Profile not found');
        final branchLabel = branches.where((b) => d.branchIds.contains(b.id)).map((b) => b.name).join(', ');
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          DoctorCard(d, branchLabel: branchLabel),
          InfoRow('Qualification', d.qualification.trim().isEmpty ? 'Not mentioned' : d.qualification.trim()),
          InfoRow('Branches', branchLabel),
          const SizedBox(height: 16),
          FilledButton(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) => FormPage(
                        title: 'Edit profile',
                        fields: [
                          Field('qualification', 'Qualification', initial: d.qualification),
                          Field('experience', 'Experience (years)', type: FieldType.number, initial: d.experience),
                          Field('profileImageUrl', 'Photo URL (https)', initial: d.profileImageUrl, required: false),
                        ],
                        onSave: (v) => ref.read(catalogProvider).updateOwnDoctorProfile(me.uid, {
                          'qualification': v['qualification'],
                          'experience': int.parse(v['experience'] as String),
                          'profileImageUrl': v['profileImageUrl'],
                        }),
                      ))),
              child: const Text('Edit')),
        ]);
      }),
    ]);
  }
}

class DoctorAppointmentListScreen extends ConsumerStatefulWidget {
  const DoctorAppointmentListScreen({super.key});
  @override
  ConsumerState<DoctorAppointmentListScreen> createState() => _DoctorListState();
}

class _DoctorListState extends ConsumerState<DoctorAppointmentListScreen> {
  AppointmentStatus? _status;
  @override
  Widget build(BuildContext context) => AppPage(title: 'Appointments', children: [
        Wrap(spacing: 8, children: [
          for (final s in [null, ...AppointmentStatus.values])
            ChoiceChip(label: Text(s?.label ?? 'All'), selected: _status == s, onSelected: (_) => setState(() => _status = s)),
        ]),
        AsyncView(ref.watch(appointmentsProvider), builder: (all) {
          final items = all.where((a) => _status == null || a.status == _status).toList();
          if (items.isEmpty) return const EmptyStateWidget('No appointments');
          return Column(children: [
            for (final a in items)
              AppointmentCard(a, showPatient: true, onTap: () => context.push('/doctor/appointment/${a.id}')),
          ]);
        }),
      ]);
}

class DoctorAppointmentDetailsScreen extends ConsumerWidget {
  const DoctorAppointmentDetailsScreen(this.appointmentId, {super.key});
  final String appointmentId;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(meProvider);
    final hospital = ref.watch(hospitalProvider(me.hospitalId!)).value;
    return AppPage(title: 'Appointment', children: [
      AsyncView(ref.watch(appointmentProvider(appointmentId)), builder: (a) {
        if (a == null) return const EmptyStateWidget('Appointment not found');
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          AppointmentDetails(a),
          const SizedBox(height: 16),
          StatusActions(a,
              options: nextStatuses(a, UserRole.doctor, doctorsCanDecide: hospital?.doctorsCanDecide ?? false)),
          if (a.status == AppointmentStatus.confirmed)
            FilledButton(
                onPressed: () => context.push('/doctor/consult/${a.id}'), child: const Text('Start consultation')),
          if (a.status == AppointmentStatus.completed)
            OutlinedButton(
                onPressed: () => context.push('/prescription/${a.id}'), child: const Text('View prescription')),
          const SectionTitle('My previous consultations with this patient'),
          AsyncView(ref.watch(historyProvider(a.patientId)), builder: (items) {
            if (items.isEmpty) return const Text('None');
            return Column(children: [
              for (final p in items)
                Card(
                    child: ListTile(
                        title: Text(p.diagnosis),
                        subtitle: Text(formatDayKey(p.dayKey)),
                        onTap: () => context.push('/prescription/${p.id}'))),
            ]);
          }),
        ]);
      }),
    ]);
  }
}

class ConsultationScreen extends StatefulWidget {
  const ConsultationScreen(this.appointmentId, {super.key});
  final String appointmentId;
  @override
  State<ConsultationScreen> createState() => _ConsultationScreenState();
}

class _ConsultationScreenState extends State<ConsultationScreen> {
  final _form = GlobalKey<FormState>();
  String _diagnosis = '', _notes = '';
  @override
  Widget build(BuildContext context) => AppPage(title: 'Consultation', children: [
        Form(
          key: _form,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            TextFormField(
                decoration: const InputDecoration(labelText: 'Diagnosis'),
                maxLines: 2,
                validator: (v) => (v ?? '').trim().isEmpty ? 'Required' : null,
                onChanged: (v) => _diagnosis = v.trim()),
            const SizedBox(height: 12),
            TextFormField(
                decoration: const InputDecoration(labelText: 'Consultation notes (visible to the patient)'),
                maxLines: 5,
                onChanged: (v) => _notes = v.trim()),
            const SizedBox(height: 16),
            FilledButton(
                onPressed: () {
                  if (!_form.currentState!.validate()) return;
                  context.push('/doctor/prescribe/${widget.appointmentId}',
                      extra: (diagnosis: _diagnosis, notes: _notes));
                },
                child: const Text('Next: prescription')),
          ]),
        ),
      ]);
}

class PrescriptionCreationScreen extends ConsumerStatefulWidget {
  const PrescriptionCreationScreen(this.appointmentId, this.draft, {super.key});
  final String appointmentId;
  final ConsultationDraft draft;
  @override
  ConsumerState<PrescriptionCreationScreen> createState() => _PrescriptionState();
}

class _PrescriptionState extends ConsumerState<PrescriptionCreationScreen> {
  final _medicines = <Medicine>[];
  String _advice = '';
  DateTime? _followUp;
  bool _busy = false;

  Future<void> _addMedicine() async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => FormPage(
              title: 'Add medicine',
              success: 'Added',
              fields: const [
                Field('name', 'Medicine name'),
                Field('dosage', 'Strength / dose'),
                Field('instructions', 'When and for how long'),
              ],
              onSave: (v) async => setState(() => _medicines.add(Medicine(
                  name: v['name'] as String,
                  dosage: v['dosage'] as String,
                  instructions: v['instructions'] as String))),
            )));
  }

  Future<void> _save(Appointment a) async {
    if (!await confirm(context, 'Save the prescription and complete this appointment? It cannot be edited later.')) return;
    if (!mounted) return;
    setState(() => _busy = true);
    final ok = await runAction(
        context,
        () => ref.read(appointmentRepoProvider).complete(a,
            diagnosis: widget.draft.diagnosis,
            medicines: _medicines,
            dosageInstructions: _advice,
            notes: widget.draft.notes,
            followUpDate: _followUp == null ? '' : formatDayKey(dayKeyOf(_followUp!))),
        success: 'Consultation completed');
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) context.go('/doctor');
  }

  @override
  Widget build(BuildContext context) => AppPage(title: 'Prescription', children: [
        for (final m in _medicines)
          Card(
              child: ListTile(
                  title: Text('${m.name}  ${m.dosage}'),
                  subtitle: Text(m.instructions),
                  trailing: IconButton(
                      icon: const Icon(Icons.delete), onPressed: () => setState(() => _medicines.remove(m))))),
        OutlinedButton.icon(onPressed: _addMedicine, icon: const Icon(Icons.add), label: const Text('Add medicine')),
        const SizedBox(height: 12),
        TextFormField(
            decoration: const InputDecoration(labelText: 'General dosage instructions'),
            maxLines: 3,
            onChanged: (v) => _advice = v.trim()),
        NavTile(_followUp == null ? 'Set follow-up date' : 'Follow-up: ${formatDayKey(dayKeyOf(_followUp!))}',
            Icons.event_repeat, () async {
          final now = DateTime.now();
          final picked = await showDatePicker(
              context: context, firstDate: now, lastDate: now.add(const Duration(days: 365)), initialDate: _followUp ?? now);
          if (picked != null) setState(() => _followUp = picked);
        }),
        AsyncView(ref.watch(appointmentProvider(widget.appointmentId)),
            builder: (a) => FilledButton(
                onPressed: _busy || a == null || a.status != AppointmentStatus.confirmed ? null : () => _save(a),
                child: const Text('Save and complete'))),
      ]);
}

class DoctorScheduleScreen extends ConsumerWidget {
  const DoctorScheduleScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(meProvider);
    final hospitalAsync = ref.watch(hospitalProvider(me.hospitalId!));
    final doctorAsync = ref.watch(doctorProvider(me.uid));
    final branches = {for (final b in ref.watch(branchesProvider(me.hospitalId)).value ?? <Branch>[]) b.id: b.name};
    final allowed = hospitalAsync.value?.doctorsManageSchedule ?? false;
    final doctor = doctorAsync.value;
    final upcoming = (ref.watch(appointmentsProvider).value ?? const <Appointment>[])
        .where((a) => a.isUpcoming)
        .toList();

    void edit([Schedule? s]) {
      if (doctor == null) return;
      Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => ScheduleSessionForm(
          hospitalId: me.hospitalId!,
          doctorId: doctor.id,
          branchIds: doctor.branchIds,
          schedule: s,
        ),
      ));
    }

    return AppPage(
      title: 'My schedule',
      fab: allowed && doctor != null
          ? FloatingActionButton.extended(onPressed: edit, icon: const Icon(Icons.add), label: const Text('Add session'))
          : null,
      children: [
        AsyncView(doctorAsync, builder: (d) {
          if (d == null) return const SizedBox.shrink();
          return Card(
            child: SwitchListTile(
              title: Text(d.isOnDuty ? 'Duty status: In duty' : 'Duty status: Off duty'),
              subtitle: Text(d.isOnDuty
                  ? 'Accepting new bookings on active sessions.'
                  : 'New bookings are blocked while you are off duty.'),
              value: d.isOnDuty,
              onChanged: (v) => runAction(
                context,
                () => ref.read(catalogProvider).setDoctorDuty(me.uid, v),
                success: v ? 'You are now in duty' : 'You are now off duty',
              ),
            ),
          );
        }),
        AsyncView(hospitalAsync, builder: (hospital) {
          final canManage = hospital?.doctorsManageSchedule ?? false;
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(canManage
                  ? 'Tap a session to edit its times, switch sessions on/off, or add a new session.'
                  : 'Your hospital admin manages your schedule. You can still toggle your duty status above. '
                    'Ask your admin to enable "Doctors may manage their own schedules" in Hospital Profile.'),
            ),
            AsyncView(ref.watch(schedulesProvider((hospitalId: me.hospitalId!, doctorId: me.uid))), builder: (items) {
              if (items.isEmpty) return const EmptyStateWidget('No schedule published yet');
              return Column(children: [
                for (final s in items)
                  Card(
                    child: SwitchListTile(
                      title: Text(s.label),
                      subtitle: Text('${branches[s.branchId] ?? ''} - ${s.slotDuration} min, ${s.capacity} per slot'),
                      value: s.isActive,
                      secondary: canManage
                          ? IconButton(
                              tooltip: 'Edit session',
                              icon: const Icon(Icons.edit),
                              onPressed: () => edit(s),
                            )
                          : null,
                      onChanged: canManage
                          ? (v) async {
                              if (!v) {
                                final affected = upcoming.where((a) => a.branchId == s.branchId).length;
                                if (affected > 0 &&
                                    !await confirm(
                                      context,
                                      'You have $affected upcoming appointment(s) at ${branches[s.branchId] ?? 'this branch'}. '
                                      'Turning this session off only pauses new bookings; existing appointments stay scheduled. Continue?',
                                    )) {
                                  return;
                                }
                              }
                              if (!context.mounted) return;
                              await runAction(
                                context,
                                () => ref.read(catalogProvider).saveSchedule(me, s.hospitalId, s.id, {'isActive': v}),
                              );
                            }
                          : null,
                    ),
                  ),
              ]);
            }),
          ]);
        }),
      ],
    );
  }
}
