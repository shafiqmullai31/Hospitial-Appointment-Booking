import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/formatters.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/form_page.dart';
import '../../../core/widgets/widgets.dart';
import '../../../models/models.dart';
import '../../../providers/providers.dart';
import '../../branches/presentation/branch_screens.dart';
import '../../hospital_admin/presentation/reports.dart';
import '../../hospitals/presentation/cards.dart';
import '../../hospitals/presentation/hospital_form.dart';

void _open(BuildContext context, Widget page) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

final patientCountProvider = FutureProvider.autoDispose(
    (ref) => ref.watch(catalogProvider).count('users', where: {'role': 'patient'}));

final auditProvider = StreamProvider.autoDispose<List<AuditLog>>((ref) => ref
    .watch(firestoreProvider)
    .col('auditLogs')
    .orderBy('timestamp', descending: true)
    .limit(200)
    .snapshots()
    .map((s) => s.docs.map(AuditLog.fromDoc).toList()));

class SuperAdminDashboard extends ConsumerWidget {
  const SuperAdminDashboard({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hospitals = ref.watch(hospitalsProvider).value;
    final appointments = ref.watch(appointmentsProvider).value;
    final today = dayKeyOf(DateTime.now());
    String n(Object? v) => v?.toString() ?? '...';
    return AppPage(
      title: 'Platform dashboard',
      actions: [
        IconButton(tooltip: 'Account', onPressed: () => context.push('/profile'), icon: const Icon(Icons.settings)),
      ],
      children: [
        Wrap(spacing: 8, children: [
          DashboardStatCard('Hospitals', n(hospitals?.length), Icons.local_hospital),
          DashboardStatCard('Active', n(hospitals?.where((h) => h.isActive).length), Icons.check_circle),
          DashboardStatCard('Inactive', n(hospitals?.where((h) => !h.isActive).length), Icons.block),
          DashboardStatCard('Branches', n(ref.watch(branchesProvider(null)).value?.length), Icons.apartment),
          DashboardStatCard('Hospital admins', n(ref.watch(hospitalAdminsProvider).value?.length), Icons.manage_accounts),
          DashboardStatCard('Doctors', n(ref.watch(doctorsProvider(null)).value?.length), Icons.medical_services),
          DashboardStatCard('Patients', n(ref.watch(patientCountProvider).value), Icons.people),
          DashboardStatCard('Appointments', n(appointments?.length), Icons.event),
          DashboardStatCard("Today's", n(appointments?.where((a) => a.dayKey == today).length), Icons.today),
        ]),
        NavTile('Hospitals and branches', Icons.local_hospital, () => context.push('/super/hospitals')),
        NavTile('Hospital admins', Icons.manage_accounts, () => context.push('/super/admins')),
        NavTile('All users', Icons.people, () => context.push('/super/users')),
        NavTile('Platform reports', Icons.bar_chart, () => context.push('/super/reports')),
        NavTile('Audit log', Icons.history, () => context.push('/super/audit')),
      ],
    );
  }
}

class HospitalManagementScreen extends ConsumerStatefulWidget {
  const HospitalManagementScreen({super.key});
  @override
  ConsumerState<HospitalManagementScreen> createState() => _HospitalManagementState();
}

class _HospitalManagementState extends ConsumerState<HospitalManagementScreen> {
  String _query = '';
  @override
  Widget build(BuildContext context) => AppPage(
        title: 'Hospitals',
        fab: FloatingActionButton.extended(
            onPressed: () => _open(context, const AddHospitalScreen()),
            icon: const Icon(Icons.add),
            label: const Text('Add hospital')),
        children: [
          AppSearchBar(hint: 'Search hospitals', onChanged: (v) => setState(() => _query = v.toLowerCase())),
          AsyncView(ref.watch(hospitalsProvider), builder: (all) {
            final items = all.where((h) => h.name.toLowerCase().contains(_query)).toList();
            if (items.isEmpty) return const EmptyStateWidget('No hospitals');
            return Column(children: [
              for (final h in items) HospitalCard(h, onTap: () => _open(context, AdminHospitalDetailsScreen(h.id))),
            ]);
          }),
        ],
      );
}

class AddHospitalScreen extends StatelessWidget {
  const AddHospitalScreen({super.key});
  @override
  Widget build(BuildContext context) => const HospitalForm(superAdmin: true);
}

class AdminHospitalDetailsScreen extends ConsumerWidget {
  const AdminHospitalDetailsScreen(this.hospitalId, {super.key});
  final String hospitalId;
  @override
  Widget build(BuildContext context, WidgetRef ref) => AppPage(title: 'Hospital details', children: [
        AsyncView(ref.watch(hospitalProvider(hospitalId)), builder: (h) {
          if (h == null) return const EmptyStateWidget('Not found');
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            HospitalCard(h),
            InfoRow('Address', '${h.address}, ${h.city}, ${h.state}'),
            InfoRow('Contact', '${h.phone}  ${h.email}'),
            NavTile('Edit hospital', Icons.edit, () => _open(context, HospitalForm(hospital: h, superAdmin: true))),
            NavTile('Manage branches', Icons.apartment, () => _open(context, BranchManagementScreen(h.id))),
            NavTile(h.isActive ? 'Deactivate hospital' : 'Activate hospital', Icons.power_settings_new, () async {
              if (!await confirm(context, '${h.isActive ? 'Deactivate' : 'Activate'} ${h.name}?')) return;
              if (!context.mounted) return;
              await runAction(
                  context,
                  () => ref.read(catalogProvider).saveHospital(ref.read(meProvider), h, {'isActive': !h.isActive}),
                  success: 'Updated');
            }),
          ]);
        }),
      ]);
}

class HospitalAdminManagementScreen extends ConsumerWidget {
  const HospitalAdminManagementScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hospitals = {for (final h in ref.watch(hospitalsProvider).value ?? <Hospital>[]) h.id: h.name};
    void edit(AppUser u) => _open(
        context,
        FormPage(
          title: u.email,
          fields: [
            Field('name', 'Name', initial: u.name),
            Field('phone', 'Phone', type: FieldType.phone, initial: u.phone),
            Field('hospitalId', 'Assigned hospital',
                type: FieldType.dropdown, initial: u.hospitalId, options: Map.of(hospitals)),
            Field('isActive', 'Active', type: FieldType.toggle, initial: u.isActive),
          ],
          onSave: (v) => ref.read(catalogProvider).updateUser(ref.read(meProvider), u, Map.of(v)),
        ));
    return AppPage(
      title: 'Hospital admins',
      fab: FloatingActionButton.extended(
          onPressed: () => _open(context, const CreateHospitalAdminScreen()),
          icon: const Icon(Icons.person_add),
          label: const Text('Create admin')),
      children: [
        AsyncView(ref.watch(hospitalAdminsProvider), builder: (items) {
          if (items.isEmpty) return const EmptyStateWidget('No hospital admins yet');
          return Column(children: [
            for (final u in items)
              Card(
                  child: ListTile(
                title: Text(u.name),
                subtitle: Text('${u.email}\n${hospitals[u.hospitalId] ?? ''}${u.isActive ? '' : ' (inactive)'}'),
                isThreeLine: true,
                onTap: () => edit(u),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Send password reset e-mail',
                      icon: const Icon(Icons.lock_reset),
                      onPressed: () async {
                        if (!await confirm(context, 'Send a password reset e-mail to ${u.email}?')) return;
                        if (!context.mounted) return;
                        await runAction(context, () => ref.read(authRepoProvider).resetPassword(u.email),
                            success: 'Password reset e-mail sent');
                      },
                    ),
                    IconButton(
                      tooltip: 'Delete admin',
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () async {
                        if (!await confirm(
                          context,
                          'Delete ${u.name} (${u.email})?\n\n'
                          'This deletes their profile and immediately blocks sign-in. '
                          'To permanently remove the login email from Firebase Auth (Spark plan), '
                          'also delete it in Firebase Console > Authentication > Users.',
                        )) {
                          return;
                        }
                        if (!context.mounted) return;
                        await runAction(context, () => ref.read(catalogProvider).deleteUser(ref.read(meProvider), u),
                            success: 'Admin deleted');
                      },
                    ),
                  ],
                ),
              )),
          ]);
        }),
      ],
    );
  }
}

class UserManagementScreen extends ConsumerStatefulWidget {
  const UserManagementScreen({super.key});
  @override
  ConsumerState<UserManagementScreen> createState() => _UserManagementState();
}

class _UserManagementState extends ConsumerState<UserManagementScreen> {
  String _query = '';
  UserRole? _roleFilter;

  static String _roleLabel(UserRole role) => switch (role) {
        UserRole.superAdmin => 'Super Admin',
        UserRole.hospitalAdmin => 'Hospital Admin',
        UserRole.doctor => 'Doctor',
        UserRole.patient => 'Patient',
      };

  @override
  Widget build(BuildContext context) {
    final hospitals = {for (final h in ref.watch(hospitalsProvider).value ?? <Hospital>[]) h.id: h.name};
    final me = ref.watch(meProvider);

    void edit(AppUser u) {
      if (u.role == UserRole.superAdmin) {
        context.push('/profile');
        return;
      }
      _open(
        context,
        FormPage(
          title: 'Edit ${_roleLabel(u.role)}',
          fields: [
            Field('name', 'Name', initial: u.name),
            Field('phone', 'Phone', type: FieldType.phone, initial: u.phone, required: false),
            if (u.role == UserRole.hospitalAdmin)
              Field('hospitalId', 'Assigned hospital',
                  type: FieldType.dropdown, initial: u.hospitalId, options: Map.of(hospitals))
            else
              Field('city', 'City', initial: u.city, required: false),
            Field('isActive', 'Active', type: FieldType.toggle, initial: u.isActive),
          ],
          onSave: (v) => ref.read(catalogProvider).updateUser(me, u, Map.of(v)),
        ),
      );
    }

    return AppPage(
      title: 'All users',
      children: [
        AppSearchBar(hint: 'Search by name or e-mail', onChanged: (v) => setState(() => _query = v.toLowerCase())),
        Wrap(
          spacing: 8,
          children: [
            ChoiceChip(
              label: const Text('All'),
              selected: _roleFilter == null,
              onSelected: (_) => setState(() => _roleFilter = null),
            ),
            for (final role in [UserRole.hospitalAdmin, UserRole.doctor, UserRole.patient, UserRole.superAdmin])
              ChoiceChip(
                label: Text(_roleLabel(role)),
                selected: _roleFilter == role,
                onSelected: (_) => setState(() => _roleFilter = role),
              ),
          ],
        ),
        const SizedBox(height: 8),
        AsyncView(ref.watch(allUsersProvider), builder: (all) {
          final items = all.where((u) {
            if (_roleFilter != null && u.role != _roleFilter) return false;
            if (_query.isEmpty) return true;
            return u.name.toLowerCase().contains(_query) || u.email.toLowerCase().contains(_query);
          }).toList()
            ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
          if (items.isEmpty) return const EmptyStateWidget('No matching users');
          return Column(children: [
            for (final u in items)
              Card(
                child: ListTile(
                  title: Text('${u.name.isEmpty ? u.email : u.name}${u.isActive ? '' : ' (inactive)'}'),
                  subtitle: Text(
                    '${_roleLabel(u.role)}  •  ${u.email}'
                    '${u.hospitalId == null ? '' : '\n${hospitals[u.hospitalId] ?? u.hospitalId}'}',
                  ),
                  isThreeLine: u.hospitalId != null,
                  onTap: () => edit(u),
                  trailing: u.role == UserRole.superAdmin
                      ? const Icon(Icons.shield_outlined)
                      : Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: 'Send password reset e-mail',
                              icon: const Icon(Icons.lock_reset),
                              onPressed: () async {
                                if (!await confirm(
                                  context,
                                  'Send a password reset e-mail to ${u.email}?\n\n'
                                  'On Firebase Spark plan, changing another user\'s password directly '
                                  'requires Firebase Console or a reset e-mail.',
                                )) {
                                  return;
                                }
                                if (!context.mounted) return;
                                await runAction(context, () => ref.read(authRepoProvider).resetPassword(u.email),
                                    success: 'Password reset e-mail sent');
                              },
                            ),
                            IconButton(
                              tooltip: 'Delete user',
                              icon: const Icon(Icons.delete_outline),
                              onPressed: () async {
                                if (!await confirm(
                                  context,
                                  'Delete ${_roleLabel(u.role)} ${u.name} (${u.email})?\n\n'
                                  'This deletes their profile and immediately blocks access. '
                                  'To permanently remove the login email from Firebase Auth (Spark plan), '
                                  'also delete it in Firebase Console > Authentication > Users.',
                                )) {
                                  return;
                                }
                                if (!context.mounted) return;
                                await runAction(context, () => ref.read(catalogProvider).deleteUser(me, u),
                                    success: 'User deleted');
                              },
                            ),
                          ],
                        ),
                ),
              ),
          ]);
        }),
      ],
    );
  }
}

class CreateHospitalAdminScreen extends ConsumerWidget {
  const CreateHospitalAdminScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hospitals = ref.watch(hospitalsProvider).value;
    if (hospitals == null) return const Scaffold(body: LoadingWidget());
    return FormPage(
      title: 'Create hospital admin',
      success: 'Admin created. They can sign in with this password and change it from Profile.',
      fields: [
        const Field('name', 'Name'),
        const Field('email', 'Login e-mail', type: FieldType.email),
        const Field('phone', 'Phone', type: FieldType.phone),
        const Field('password', 'Password', type: FieldType.password, validator: Validators.password),
        Field('hospitalId', 'Hospital', type: FieldType.dropdown, options: {for (final h in hospitals) h.id: h.name}),
      ],
      onSave: (v) => ref.read(catalogProvider).createHospitalAdmin(ref.read(meProvider),
          name: v['name'] as String,
          email: v['email'] as String,
          phone: v['phone'] as String,
          password: v['password'] as String,
          hospitalId: v['hospitalId'] as String),
    );
  }
}

class PlatformReportsScreen extends ConsumerWidget {
  const PlatformReportsScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hospitals = ref.watch(hospitalsProvider).value ?? [];
    final doctors = ref.watch(doctorsProvider(null)).value ?? [];
    final names = {for (final h in hospitals) h.id: h.name};
    return AppPage(title: 'Platform reports', children: [
      AsyncView(ref.watch(appointmentsProvider), builder: (list) {
        final patients = <String, Set<String>>{};
        for (final a in list) {
          patients.putIfAbsent(a.hospitalName, () => {}).add(a.patientId);
        }
        final doctorCounts = <String, int>{};
        for (final d in doctors) {
          doctorCounts.update(names[d.hospitalId] ?? d.hospitalId, (n) => n + 1, ifAbsent: () => 1);
        }
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          ReportSection('Doctors per hospital', doctorCounts),
          ReportSection('Patients per hospital', {for (final e in patients.entries) e.key: e.value.length}),
          ReportSection('Appointments per hospital', countBy(list, (a) => a.hospitalName)),
          ReportSection('Monthly appointment trend', countBy(list, monthOf)),
          const SectionTitle('Active hospital organizations'),
          for (final h in hospitals.where((h) => h.isActive)) Text(h.name),
        ]);
      }),
    ]);
  }
}

class AuditLogScreen extends ConsumerWidget {
  const AuditLogScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hospitals = {for (final h in ref.watch(hospitalsProvider).value ?? <Hospital>[]) h.id: h.name};
    return AppPage(title: 'Audit log', children: [
      AsyncView(ref.watch(auditProvider), builder: (logs) {
        if (logs.isEmpty) return const EmptyStateWidget('No activity yet');
        return Column(children: [
          for (final l in logs)
            Card(
                child: ListTile(
              title: Text('${l.action}  -  ${hospitals[l.hospitalId] ?? l.hospitalId}'),
              subtitle: Text('${l.actorRole} ${l.actorUid}\n${l.entityType}/${l.entityId}\n${l.timestamp.toLocal()}'),
              isThreeLine: true,
            )),
        ]);
      }),
    ]);
  }
}
