import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/errors/error_text.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/form_page.dart';
import '../../../core/widgets/widgets.dart';
import '../../../models/models.dart';
import '../../../providers/providers.dart';
import '../../appointments/domain/booking_rules.dart';
import '../../hospitals/presentation/cards.dart';

class DoctorDetailsScreen extends ConsumerWidget {
  const DoctorDetailsScreen(this.doctorId, this.branchId, {super.key});
  final String doctorId, branchId;
  @override
  Widget build(BuildContext context, WidgetRef ref) => AppPage(title: 'Doctor', children: [
        AsyncView(ref.watch(doctorProvider(doctorId)), builder: (d) {
          if (d == null) return const EmptyStateWidget('Doctor not found');
          final hospital = ref.watch(hospitalProvider(d.hospitalId)).value;
          final branch = ref.watch(branchesProvider(d.hospitalId)).value?.where((b) => b.id == branchId).firstOrNull;
          final schedules = ref.watch(schedulesProvider((hospitalId: d.hospitalId, doctorId: d.id)));
          final qualification = d.qualification.trim().isEmpty ? 'Not mentioned' : d.qualification.trim();
          final activeHere = (schedules.value ?? const <Schedule>[])
              .where((s) => s.branchId == branchId && s.isActive)
              .toList();
          final canBook = d.isActive && d.isOnDuty && d.branchIds.contains(branchId) && activeHere.isNotEmpty;
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            DoctorCard(d, branchLabel: branch?.name),
            InfoRow('Specialization', d.specialization),
            InfoRow('Qualification', qualification),
            InfoRow('Branch', branch?.name ?? ''),
            InfoRow('Hospital', hospital?.name ?? ''),
            InfoRow('Status', !d.isActive ? 'Inactive' : (d.isOnDuty ? 'In duty' : 'Off duty')),
            if (!d.isOnDuty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Text('This doctor is currently off duty and not accepting new bookings.'),
              ),
            const SectionTitle('Availability'),
            AsyncView(schedules, builder: (all) {
              final here = all.where((s) => s.branchId == branchId && s.isActive).toList();
              if (here.isEmpty) {
                return const EmptyStateWidget('No schedule published for this branch yet. Ask the hospital admin or doctor to add available slots.');
              }
              return Column(children: [
                for (final s in here) ListTile(leading: const Icon(Icons.schedule), title: Text(s.label)),
              ]);
            }),
            FilledButton(
                onPressed: canBook
                    ? () => context.push('/patient/doctor/$doctorId/$branchId/schedule')
                    : null,
                child: const Text('View available slots')),
          ]);
        }),
      ]);
}

class ScheduleSelectionScreen extends ConsumerStatefulWidget {
  const ScheduleSelectionScreen(this.doctorId, this.branchId, {super.key});
  final String doctorId, branchId;
  @override
  ConsumerState<ScheduleSelectionScreen> createState() => _ScheduleSelectionScreenState();
}

class _ScheduleSelectionScreenState extends ConsumerState<ScheduleSelectionScreen> {
  int? _dayKey;

  @override
  Widget build(BuildContext context) => AppPage(title: 'Choose date and time', children: [
        AsyncView(ref.watch(doctorProvider(widget.doctorId)), builder: (d) {
          if (d == null) return const EmptyStateWidget('Doctor not found');
          if (!d.isActive) return const EmptyStateWidget('This doctor is currently inactive.');
          if (!d.isOnDuty) return const EmptyStateWidget('This doctor is currently off duty.');
          return AsyncView(ref.watch(branchesProvider(d.hospitalId)), builder: (branches) {
            final branch = branches.where((b) => b.id == widget.branchId).firstOrNull;
            if (branch == null) return const EmptyStateWidget('Branch not found');
            if (!branch.isActive) return const EmptyStateWidget('This branch is currently inactive.');
            return AsyncView(ref.watch(schedulesProvider((hospitalId: d.hospitalId, doctorId: d.id))), builder: (schedules) {
              final here = schedules.where((s) => s.branchId == widget.branchId && s.isActive).toList();
              if (here.isEmpty) {
                return const EmptyStateWidget('No active schedule published for this branch yet.');
              }
              final today = branchNow(branch.utcOffsetMinutes);
              final days = [
                for (var i = 0; i < 30; i++) dayKeyOf(DateTime.utc(today.year, today.month, today.day + i))
              ].where((k) => slotsFor(here, k, const {}, utcOffsetMinutes: branch.utcOffsetMinutes).isNotEmpty).toList();
              if (days.isEmpty) {
                return const EmptyStateWidget('No upcoming dates available in the next 30 days (all scheduled times may have already passed).');
              }
              final day = days.contains(_dayKey) ? _dayKey! : days.first;

              return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Wrap(spacing: 8, runSpacing: 4, children: [
                  for (final k in days)
                    ChoiceChip(label: Text(formatDayKey(k)), selected: k == day, onSelected: (_) => setState(() => _dayKey = k)),
                ]),
                const SectionTitle('Time slots'),
                AsyncView(
                    ref.watch(takenSeatsProvider((doctorId: d.id, hospitalId: d.hospitalId, dayKey: day))),
                    builder: (taken) => Wrap(spacing: 8, runSpacing: 8, children: [
                          for (final s in slotsFor(here, day, taken, utcOffsetMinutes: branch.utcOffsetMinutes))
                            ScheduleSlotCard(
                              label: s.available ? formatMinute(s.minute) : '${formatMinute(s.minute)} full',
                              enabled: s.available,
                              onTap: () => context.push(
                                  '/patient/doctor/${d.id}/${branch.id}/book?day=$day&minute=${s.minute}'),
                            ),
                        ])),
              ]);
            });
          });
        }),
      ]);
}

class AppointmentBookingScreen extends ConsumerWidget {
  const AppointmentBookingScreen(this.doctorId, this.branchId, {super.key, required this.dayKey, required this.minute});
  final String doctorId, branchId;
  final int dayKey, minute;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final doctorAsync = ref.watch(doctorProvider(doctorId));
    return doctorAsync.when(
      loading: () => const Scaffold(body: LoadingWidget()),
      error: (e, _) => Scaffold(body: ErrorStateWidget(e)),
      data: (doctor) {
        if (doctor == null) return const Scaffold(body: EmptyStateWidget('Doctor not found'));
        if (!doctor.isActive || !doctor.isOnDuty) {
          return const Scaffold(body: EmptyStateWidget('This doctor is not accepting bookings right now.'));
        }
        final hospitalAsync = ref.watch(hospitalProvider(doctor.hospitalId));
        final branchesAsync = ref.watch(branchesProvider(doctor.hospitalId));
        final schedulesAsync = ref.watch(schedulesProvider((hospitalId: doctor.hospitalId, doctorId: doctorId)));
        final departmentsAsync = ref.watch(departmentsProvider(doctor.hospitalId));

        final err = hospitalAsync.error ?? branchesAsync.error ?? schedulesAsync.error ?? departmentsAsync.error;
        if (err != null) return Scaffold(body: ErrorStateWidget(err));

        final hospital = hospitalAsync.value;
        final branch = branchesAsync.value?.where((b) => b.id == branchId).firstOrNull;
        final schedules = schedulesAsync.value;
        final departments = departmentsAsync.value;
        if (hospital == null || branch == null || schedules == null || departments == null) {
          if (hospitalAsync.hasValue && branchesAsync.hasValue && (hospital == null || branch == null)) {
            return const Scaffold(body: EmptyStateWidget('Hospital or branch not found.'));
          }
          return const Scaffold(body: LoadingWidget());
        }
        if (!hospital.isActive || !branch.isActive) {
          return const Scaffold(body: EmptyStateWidget('This hospital or branch is currently inactive.'));
        }
        final own = departments.where((d) => d.branchId == branchId && doctor.departmentIds.contains(d.id)).toList();

        return FormPage(
          title: 'Book: ${doctor.name}, ${formatDayKey(dayKey)} ${formatMinute(minute)}',
          submitLabel: 'Review booking',
          popOnSuccess: false,
          success: 'Done',
          fields: [
            if (own.isNotEmpty)
              Field('department', 'Department',
                  type: FieldType.dropdown, initial: own.first.id, options: {for (final d in own) d.id: d.name}),
            const Field('type', 'Appointment type',
                type: FieldType.dropdown,
                initial: 'Consultation',
                options: {'Consultation': 'Consultation', 'Follow-up': 'Follow-up', 'Health check': 'Health check'}),
            const Field('reason', 'Reason for consultation', type: FieldType.multiline),
          ],
          onSave: (v) async {
            final ok = await confirm(
                context,
                '${hospital.name}\n${branch.name}\n${doctor.name}\n${formatDayKey(dayKey)} at ${formatMinute(minute)}\n'
                '${v['type']}\n\nConfirm booking?');
            if (!ok) throw const ActionCancelled();
            final slot = slotsFor(schedules.where((s) => s.branchId == branchId).toList(), dayKey, const {},
                    utcOffsetMinutes: branch.utcOffsetMinutes)
                .where((s) => s.minute == minute)
                .firstOrNull;
            if (slot == null) throw AppException('This slot is no longer available.');
            final id = await ref.read(appointmentRepoProvider).book(
                  patient: ref.read(meProvider),
                  hospital: hospital,
                  branch: branch,
                  doctor: doctor,
                  slot: slot,
                  dayKey: dayKey,
                  departmentId: v['department'] as String? ?? '',
                  type: v['type'] as String,
                  reason: (v['reason'] as String).trim(),
                );
            if (context.mounted) context.go('/patient/confirmation/$id');
          },
        );
      },
    );
  }
}

class AppointmentConfirmationScreen extends ConsumerWidget {
  const AppointmentConfirmationScreen(this.appointmentId, {super.key});
  final String appointmentId;
  @override
  Widget build(BuildContext context, WidgetRef ref) => AppPage(title: 'Booked', children: [
        const Icon(Icons.check_circle, size: 80, color: Colors.teal),
        AsyncView(ref.watch(appointmentProvider(appointmentId)), builder: (Appointment? a) {
          if (a == null) return const LoadingWidget();
          return AppointmentCard(a);
        }),
        const SizedBox(height: 16),
        FilledButton(onPressed: () => context.go('/patient'), child: const Text('Back to home')),
      ]);
}
