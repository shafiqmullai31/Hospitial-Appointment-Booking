import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/formatters.dart';
import '../../../core/widgets/widgets.dart';
import '../../../models/models.dart';
import '../../../providers/providers.dart';
import '../../hospitals/presentation/cards.dart';
import '../../hospitals/presentation/hospital_form.dart';
import 'reports.dart';

class HospitalAdminDashboard extends ConsumerWidget {
  const HospitalAdminDashboard({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(meProvider);
    final hid = me.hospitalId!;
    final hospital = ref.watch(hospitalProvider(hid)).value;
    final actions = [
      IconButton(tooltip: 'Account', onPressed: () => context.push('/profile'), icon: const Icon(Icons.settings)),
    ];
    if (hospital != null && !hospital.isActive) {
      return AppPage(title: hospital.name, actions: actions, children: const [
        EmptyStateWidget('This hospital has been deactivated. Contact app support.', icon: Icons.block),
      ]);
    }
    final branches = ref.watch(branchesProvider(hid)).value?.length;
    final doctors = ref.watch(doctorsProvider(hid)).value?.length;
    final list = ref.watch(appointmentsProvider).value;
    final today = dayKeyOf(DateTime.now());
    String n(Object? v) => v?.toString() ?? '...';

    return AppPage(title: hospital?.name ?? 'Dashboard', actions: actions, children: [
      Wrap(spacing: 8, children: [
        DashboardStatCard('Branches', n(branches), Icons.apartment),
        DashboardStatCard('Doctors', n(doctors), Icons.medical_services),
        DashboardStatCard('Patients', n(list?.map((a) => a.patientId).toSet().length), Icons.people),
        DashboardStatCard("Today's", n(list?.where((a) => a.dayKey == today).length), Icons.today),
        DashboardStatCard(
            'Pending', n(list?.where((a) => a.status == AppointmentStatus.pending).length), Icons.hourglass_top),
        DashboardStatCard(
            'Completed', n(list?.where((a) => a.status == AppointmentStatus.completed).length), Icons.done_all),
      ]),
      NavTile('Hospital profile', Icons.local_hospital, () => context.push('/hadmin/profile')),
      NavTile('Branches', Icons.apartment, () => context.push('/hadmin/branches')),
      NavTile('Departments', Icons.category, () => context.push('/hadmin/departments')),
      NavTile('Doctors and schedules', Icons.medical_services, () => context.push('/hadmin/doctors')),
      NavTile('Appointments', Icons.event, () => context.push('/hadmin/appointments')),
      NavTile('Reports', Icons.bar_chart, () => context.push('/hadmin/reports')),
    ]);
  }
}

class HospitalProfileScreen extends ConsumerWidget {
  const HospitalProfileScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hid = ref.watch(meProvider).hospitalId!;
    return AppPage(title: 'Hospital profile', children: [
      AsyncView(ref.watch(hospitalProvider(hid)), builder: (h) {
        if (h == null) return const EmptyStateWidget('Not found');
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          HospitalCard(h),
          InfoRow('Address', '${h.address}, ${h.city}'),
          InfoRow('Phone', h.phone),
          InfoRow('E-mail', h.email),
          InfoRow('Booking', h.autoConfirm ? 'Confirmed automatically' : 'Needs approval'),
          InfoRow('Cancel cut-off', '${h.cancelCutoffHours} hours'),
          const SizedBox(height: 16),
          FilledButton(
              onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => HospitalForm(hospital: h, superAdmin: false))),
              child: const Text('Edit')),
        ]);
      }),
    ]);
  }
}

class HospitalAppointmentManagementScreen extends ConsumerStatefulWidget {
  const HospitalAppointmentManagementScreen({super.key});
  @override
  ConsumerState<HospitalAppointmentManagementScreen> createState() => _HospitalAppointmentsState();
}

class _HospitalAppointmentsState extends ConsumerState<HospitalAppointmentManagementScreen> {
  String? _branch, _doctor;
  AppointmentStatus? _status;
  DateTime? _date;

  Widget _filter<T>(String label, T? value, Map<T, String> options, ValueChanged<T?> onChanged) => SizedBox(
        width: 200,
        child: DropdownButtonFormField<T?>(
          initialValue: value,
          isExpanded: true,
          decoration: InputDecoration(labelText: label),
          items: [
            DropdownMenuItem<T?>(value: null, child: const Text('All')),
            for (final o in options.entries) DropdownMenuItem<T?>(value: o.key, child: Text(o.value)),
          ],
          onChanged: (v) => setState(() => onChanged(v)),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final hid = ref.watch(meProvider).hospitalId!;
    final branches = ref.watch(branchesProvider(hid)).value ?? [];
    final doctors = ref.watch(doctorsProvider(hid)).value ?? [];
    return AppPage(title: 'Appointments', children: [
      Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
        _filter('Branch', _branch, {for (final b in branches) b.id: b.name}, (v) => _branch = v),
        _filter('Doctor', _doctor, {for (final d in doctors) d.id: d.name}, (v) => _doctor = v),
        _filter('Status', _status, {for (final s in AppointmentStatus.values) s: s.label}, (v) => _status = v),
        InputChip(
          label: Text(_date == null ? 'Any date' : formatDayKey(dayKeyOf(_date!))),
          onDeleted: _date == null ? null : () => setState(() => _date = null),
          onPressed: () async {
            final now = DateTime.now();
            final picked = await showDatePicker(
                context: context, firstDate: DateTime(2020), lastDate: DateTime(now.year + 2), initialDate: _date ?? now);
            if (picked != null) setState(() => _date = picked);
          },
        ),
      ]),
      const SizedBox(height: 8),
      AsyncView(ref.watch(appointmentsProvider), builder: (all) {
        final items = all
            .where((a) =>
                (_branch == null || a.branchId == _branch) &&
                (_doctor == null || a.doctorId == _doctor) &&
                (_status == null || a.status == _status) &&
                (_date == null || a.dayKey == dayKeyOf(_date!)))
            .toList();
        if (items.isEmpty) return const EmptyStateWidget('No matching appointments');
        return Column(children: [
          for (final a in items)
            AppointmentCard(a, showPatient: true, onTap: () => context.push('/appointment/${a.id}')),
        ]);
      }),
    ]);
  }
}

class HospitalReportsScreen extends ConsumerWidget {
  const HospitalReportsScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => AppPage(title: 'Reports', children: [
        AsyncView(ref.watch(appointmentsProvider), builder: (list) {
          final patients = list.map((a) => a.patientId).toSet().length;
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Wrap(spacing: 8, children: [
              DashboardStatCard('Appointments', '${list.length}', Icons.event),
              DashboardStatCard('Unique patients', '$patients', Icons.people),
              DashboardStatCard('Completion rate', '${(completionRate(list) * 100).round()}%', Icons.percent),
            ]),
            ReportSection('By branch', countBy(list, (a) => a.branchName)),
            ReportSection('By doctor', countBy(list, (a) => a.doctorName)),
            ReportSection('By month', countBy(list, monthOf)),
            ReportSection('By status', countBy(list, (a) => a.status.label)),
          ]);
        }),
      ]);
}
