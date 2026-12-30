import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/widgets/widgets.dart';
import '../../../models/models.dart';
import '../../../providers/providers.dart';
import '../../hospitals/presentation/cards.dart';
import '../domain/booking_rules.dart';

/// Patient's appointments, split into upcoming and past.
class MyAppointmentsScreen extends ConsumerWidget {
  const MyAppointmentsScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    Widget list(bool upcoming) => PageBody(children: [
          AsyncView(ref.watch(appointmentsProvider), builder: (all) {
            final items = all.where((a) => a.isUpcoming == upcoming).toList();
            if (items.isEmpty) return const EmptyStateWidget('Nothing here yet', icon: Icons.event_busy);
            return Column(children: [
              for (final a in items) AppointmentCard(a, onTap: () => context.push('/appointment/${a.id}')),
            ]);
          }),
        ]);
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
            title: const Text('My appointments'),
            bottom: const TabBar(tabs: [Tab(text: 'Upcoming'), Tab(text: 'History')])),
        body: TabBarView(children: [list(true), list(false)]),
      ),
    );
  }
}

class AppointmentDetails extends StatelessWidget {
  const AppointmentDetails(this.a, {super.key});
  final Appointment a;
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Align(alignment: Alignment.centerLeft, child: StatusBadge(a.status)),
        const SizedBox(height: 8),
        InfoRow('Patient', a.patientName),
        InfoRow('Doctor', a.doctorName),
        InfoRow('Hospital', a.hospitalName),
        InfoRow('Branch', a.branchName),
        InfoRow('When', a.whenLabel),
        InfoRow('Type', a.type),
        InfoRow('Reason', a.reason),
      ]);
}

/// Buttons for the status changes the current role is allowed to make.
class StatusActions extends ConsumerWidget {
  const StatusActions(this.a, {super.key, required this.options});
  final Appointment a;
  final List<AppointmentStatus> options;
  @override
  Widget build(BuildContext context, WidgetRef ref) => Wrap(spacing: 8, children: [
        for (final s in options)
          OutlinedButton(
            onPressed: () async {
              if (!await confirm(context, 'Mark this appointment as ${s.label.toLowerCase()}?')) return;
              if (!context.mounted) return;
              await runAction(
                  context, () => ref.read(appointmentRepoProvider).setStatus(ref.read(meProvider), a, s),
                  success: 'Appointment updated');
            },
            child: Text(switch (s) {
              AppointmentStatus.confirmed => 'Approve',
              AppointmentStatus.rejected => 'Reject',
              AppointmentStatus.cancelled => 'Cancel appointment',
              _ => s.label,
            }),
          ),
      ]);
}

/// Used by patients, hospital admins and the super admin.
class AppointmentDetailsScreen extends ConsumerWidget {
  const AppointmentDetailsScreen(this.appointmentId, {super.key});
  final String appointmentId;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(meProvider);
    return AppPage(title: 'Appointment', children: [
      AsyncView(ref.watch(appointmentProvider(appointmentId)), builder: (a) {
        if (a == null) return const EmptyStateWidget('Appointment not found');
        final cutoff = ref.watch(hospitalProvider(a.hospitalId)).value?.cancelCutoffHours;
        final options = me.role == UserRole.patient
            ? [if (cutoff != null && patientCanCancel(a, cutoff)) AppointmentStatus.cancelled]
            : nextStatuses(a, me.role);
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          AppointmentDetails(a),
          const SizedBox(height: 16),
          StatusActions(a, options: options),
          if (me.role == UserRole.patient && a.isOpen && cutoff != null)
            Text('You can cancel until $cutoff hours before the appointment.'),
          if (me.role == UserRole.patient && a.status == AppointmentStatus.completed)
            FilledButton(
                onPressed: () => context.push('/prescription/${a.id}'), child: const Text('View prescription')),
        ]);
      }),
    ]);
  }
}
