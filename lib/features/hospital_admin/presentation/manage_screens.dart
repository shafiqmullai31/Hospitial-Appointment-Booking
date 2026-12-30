import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/formatters.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/form_page.dart';
import '../../../core/widgets/widgets.dart';
import '../../../core/errors/error_text.dart';
import '../../../models/models.dart';
import '../../../providers/providers.dart';
import '../../hospitals/presentation/cards.dart';

void _open(BuildContext context, Widget page) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

class DepartmentManagementScreen extends ConsumerWidget {
  const DepartmentManagementScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(meProvider);
    final branches = ref.watch(branchesProvider(me.hospitalId)).value ?? [];
    final names = {for (final b in branches) b.id: b.name};
    void edit([Department? d]) => _open(
        context,
        FormPage(
          title: d == null ? 'Add department' : 'Edit department',
          fields: [
            Field('branchId', 'Branch', type: FieldType.dropdown, initial: d?.branchId, options: Map.of(names)),
            Field('name', 'Name', initial: d?.name),
            Field('description', 'Description', initial: d?.description, required: false),
            Field('isActive', 'Active', type: FieldType.toggle, initial: d?.isActive),
          ],
          onSave: (v) => ref.read(catalogProvider).saveDepartment(me, me.hospitalId!, d?.id, Map.of(v)),
        ));
    return AppPage(
      title: 'Departments',
      fab: FloatingActionButton.extended(onPressed: edit, icon: const Icon(Icons.add), label: const Text('Add department')),
      children: [
        AsyncView(ref.watch(departmentsProvider(me.hospitalId)), builder: (items) {
          if (items.isEmpty) return const EmptyStateWidget('No departments yet. Add a branch first.');
          return Column(children: [
            for (final d in items)
              Card(
                  child: ListTile(
                      title: Text(d.name),
                      subtitle: Text('${names[d.branchId] ?? ''}${d.isActive ? '' : '  (inactive)'}'),
                      onTap: () => edit(d))),
          ]);
        }),
      ],
    );
  }
}

class DoctorManagementScreen extends ConsumerWidget {
  const DoctorManagementScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(meProvider);
    final branchNames = {for (final b in ref.watch(branchesProvider(me.hospitalId)).value ?? <Branch>[]) b.id: b.name};
    return AppPage(
      title: 'Doctors',
      fab: FloatingActionButton.extended(
          onPressed: () => _open(context, const AddDoctorScreen()),
          icon: const Icon(Icons.person_add),
          label: const Text('Add doctor')),
      children: [
        AsyncView(ref.watch(doctorsProvider(me.hospitalId)), builder: (items) {
          if (items.isEmpty) return const EmptyStateWidget('No doctors yet');
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final d in items) ...[
              DoctorCard(
                d,
                branchLabel: d.branchIds.map((id) => branchNames[id] ?? id).join(', '),
                onTap: () => _open(context, AddDoctorScreen(doctor: d)),
              ),
              Wrap(
                alignment: WrapAlignment.end,
                spacing: 4,
                children: [
                  TextButton.icon(
                      onPressed: () => _open(context, DoctorScheduleManagementScreen(d)),
                      icon: const Icon(Icons.schedule),
                      label: const Text('Schedules')),
                  TextButton.icon(
                      onPressed: () async {
                        final doctorUser = ref.read(userProvider(d.id)).value ??
                            await ref.read(catalogProvider).user(d.id).first;
                        if (!context.mounted) return;
                        if (doctorUser == null || doctorUser.email.isEmpty) {
                          showMessage(context, 'Doctor login e-mail not found.');
                          return;
                        }
                        if (!await confirm(
                          context,
                          'Send a password reset e-mail to ${doctorUser.email}?\n\n'
                          'On Firebase Spark plan, changing another user\'s password directly '
                          'requires Firebase Console or a reset e-mail.',
                        )) {
                          return;
                        }
                        if (!context.mounted) return;
                        await runAction(context, () => ref.read(authRepoProvider).resetPassword(doctorUser.email),
                            success: 'Password reset e-mail sent');
                      },
                      icon: const Icon(Icons.lock_reset),
                      label: const Text('Reset password')),
                  TextButton.icon(
                      onPressed: () async {
                        if (!await confirm(
                          context,
                          'Delete ${d.name}?\n\n'
                          'This deletes their doctor profile and login access immediately. '
                          'To permanently remove the login email from Firebase Auth (Spark plan), '
                          'also delete it in Firebase Console > Authentication > Users.',
                        )) {
                          return;
                        }
                        if (!context.mounted) return;
                        await runAction(context, () => ref.read(catalogProvider).deleteDoctor(me, d),
                            success: 'Doctor deleted');
                      },
                      icon: const Icon(Icons.delete_outline),
                      label: const Text('Delete')),
                ],
              ),
            ],
          ]);
        }),
      ],
    );
  }
}

/// Creates a doctor login + profile, or edits an existing profile.
class AddDoctorScreen extends ConsumerWidget {
  const AddDoctorScreen({super.key, this.doctor});
  final Doctor? doctor;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(meProvider);
    final branches = ref.watch(branchesProvider(me.hospitalId)).value;
    final departments = ref.watch(departmentsProvider(me.hospitalId)).value;
    if (branches == null || departments == null) return const Scaffold(body: LoadingWidget());
    final d = doctor;
    final doctorUserAsync = d == null ? null : ref.watch(userProvider(d.id));
    if (d != null && doctorUserAsync!.isLoading) return const Scaffold(body: LoadingWidget());
    final doctorPhone = doctorUserAsync?.value?.phone ?? '';
    final branchNames = {for (final b in branches) b.id: b.name};
    return FormPage(
      title: d == null ? 'Add doctor' : 'Edit doctor',
      success: d == null ? 'Doctor created. They can sign in with this password and change it from Profile.' : 'Saved',
      fields: [
        Field('name', 'Doctor name', initial: d?.name),
        if (d == null) const Field('email', 'Login e-mail', type: FieldType.email),
        Field('phone', 'Phone', type: FieldType.phone, initial: d == null ? '' : doctorPhone, required: d == null),
        if (d == null) const Field('password', 'Password', type: FieldType.password, validator: Validators.password),
        Field('specialization', 'Specialization', initial: d?.specialization),
        Field('branchIds', 'Branches (up to 5)', type: FieldType.multiSelect, initial: d?.branchIds, options: Map.of(branchNames)),
        Field('departmentIds', 'Departments',
            type: FieldType.multiSelect,
            required: false,
            initial: d?.departmentIds,
            options: {for (final x in departments) x.id: '${x.name} (${branchNames[x.branchId] ?? ''})'}),
        Field('profileImageUrl', 'Photo URL (https)', initial: d?.profileImageUrl, required: false),
        Field('isActive', 'Active', type: FieldType.toggle, initial: d?.isActive),
      ],
      onSave: (v) async {
        final branchIds = (v['branchIds'] as Set).cast<String>().toList();
        if (branchIds.length > 5) throw AppException('A doctor can be assigned to at most 5 branches.');
        final profile = <String, dynamic>{
          'name': (v['name'] as String).trim(),
          'specialization': v['specialization'],
          if (d == null) 'qualification': '',
          if (d == null) 'experience': 0,
          if (d == null) 'consultationFee': 0,
          'branchIds': branchIds,
          'departmentIds': (v['departmentIds'] as Set).cast<String>().toList(),
          'profileImageUrl': v['profileImageUrl'],
          'isActive': v['isActive'],
        };
        if (d == null) {
          await ref.read(catalogProvider).createDoctor(me,
              email: v['email'] as String,
              phone: v['phone'] as String,
              password: v['password'] as String,
              profile: profile);
        } else {
          await ref.read(catalogProvider).updateDoctor(me, d, profile, phone: v['phone'] as String);
        }
      },
    );
  }
}

class ScheduleSessionForm extends ConsumerWidget {
  const ScheduleSessionForm({
    super.key,
    required this.hospitalId,
    required this.doctorId,
    required this.branchIds,
    this.schedule,
  });
  final String hospitalId;
  final String doctorId;
  final List<String> branchIds;
  final Schedule? schedule;

  static String? _time(String? v) => parseTime(v ?? '') == null ? 'Use 24-hour HH:mm' : null;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(meProvider);
    final branches = ref.watch(branchesProvider(hospitalId)).value ?? [];
    final names = {for (final b in branches) b.id: b.name};
    final s = schedule;
    return FormPage(
      title: s == null ? 'Add session' : 'Edit session',
      fields: [
        Field('branchId', 'Branch',
            type: FieldType.dropdown,
            initial: s?.branchId ?? (branchIds.length == 1 ? branchIds.first : null),
            options: {for (final id in branchIds) id: names[id] ?? id}),
        Field('weekdays', 'Repeat weekly on',
            type: FieldType.multiSelect, required: false, initial: s?.weekdays, options: Map.of(weekdayNames)),
        Field('date', 'OR one date (YYYY-MM-DD)',
            required: false,
            initial: s == null || s.dayKey == 0 ? '' : dateOfKey(s.dayKey).toIso8601String().substring(0, 10),
            validator: (v) => DateTime.tryParse(v ?? '') == null ? 'Invalid date' : null),
        Field('start', 'Start time (HH:mm)', initial: toTimeInput(s?.startMinute ?? 540), validator: _time),
        Field('end', 'End time (HH:mm)', initial: toTimeInput(s?.endMinute ?? 720), validator: _time),
        Field('slotDuration', 'Slot length (minutes, 5-240)', type: FieldType.number, initial: s?.slotDuration ?? 15),
        Field('capacity', 'Patients per slot (1-20)',
            type: FieldType.number,
            initial: s?.capacity ?? 1,
            validator: (v) => Validators.nonNegativeInt(v) ?? ((int.tryParse(v?.trim() ?? '') ?? 0) < 1 ? 'At least 1' : null)),
        Field('isActive', 'Active', type: FieldType.toggle, initial: s?.isActive),
      ],
      onSave: (v) async {
        final date = DateTime.tryParse(v['date'] as String);
        final weekdays = (v['weekdays'] as Set).cast<int>().toList()..sort();
        if (date == null && weekdays.isEmpty) throw AppException('Choose weekdays or a date.');
        final start = parseTime(v['start'] as String)!, end = parseTime(v['end'] as String)!;
        final length = int.parse(v['slotDuration'] as String);
        final capacity = int.parse(v['capacity'] as String);
        if (end <= start) throw AppException('End time must be after start time.');
        if (length < 5 || length > 240 || capacity < 1 || capacity > 20) {
          throw AppException('Slot length must be 5-240 and capacity 1-20.');
        }
        await ref.read(catalogProvider).saveSchedule(me, hospitalId, s?.id, {
          'doctorId': doctorId,
          'branchId': v['branchId'],
          'dayKey': date == null ? 0 : dayKeyOf(date),
          'weekdays': date == null ? weekdays : <int>[],
          'startMinute': start,
          'endMinute': end,
          'slotDuration': length,
          'maxPatientsPerSlot': capacity,
          'isActive': v['isActive'],
        });
      },
    );
  }
}

class DoctorScheduleManagementScreen extends ConsumerWidget {
  const DoctorScheduleManagementScreen(this.doctor, {super.key});
  final Doctor doctor;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(meProvider);
    final branches = ref.watch(branchesProvider(me.hospitalId)).value ?? [];
    final names = {for (final b in branches) b.id: b.name};
    void edit([Schedule? s]) => _open(
          context,
          ScheduleSessionForm(
            hospitalId: me.hospitalId!,
            doctorId: doctor.id,
            branchIds: doctor.branchIds,
            schedule: s,
          ),
        );
    return AppPage(
      title: 'Schedules: ${doctor.name}',
      fab: FloatingActionButton.extended(onPressed: edit, icon: const Icon(Icons.add), label: const Text('Add session')),
      children: [
        AsyncView(ref.watch(schedulesProvider((hospitalId: me.hospitalId!, doctorId: doctor.id))), builder: (items) {
          if (items.isEmpty) return const EmptyStateWidget('No sessions yet');
          return Column(children: [
            for (final s in items)
              Card(
                  child: ListTile(
                      title: Text(s.label),
                      subtitle: Text(
                          '${names[s.branchId] ?? ''} - ${s.slotDuration} min, ${s.capacity} per slot${s.isActive ? '' : ' (inactive)'}'),
                      onTap: () => edit(s))),
          ]);
        }),
      ],
    );
  }
}
