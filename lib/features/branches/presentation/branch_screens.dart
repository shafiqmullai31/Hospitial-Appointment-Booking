import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/form_page.dart';
import '../../../core/widgets/widgets.dart';
import '../../../models/models.dart';
import '../../../providers/providers.dart';
import '../../hospitals/presentation/cards.dart';

/// Shared by the super admin (any hospital) and the hospital admin (own).
class BranchManagementScreen extends ConsumerWidget {
  const BranchManagementScreen(this.hospitalId, {super.key});
  final String hospitalId;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void open([Branch? b]) => Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => AddBranchScreen(hospitalId, branch: b)));
    return AppPage(
      title: 'Branches',
      fab: FloatingActionButton.extended(onPressed: open, icon: const Icon(Icons.add), label: const Text('Add branch')),
      children: [
        AsyncView(ref.watch(branchesProvider(hospitalId)), builder: (items) {
          if (items.isEmpty) return const EmptyStateWidget('No branches yet');
          return Column(children: [for (final b in items) BranchCard(b, onTap: () => open(b))]);
        }),
      ],
    );
  }
}

class AddBranchScreen extends ConsumerWidget {
  const AddBranchScreen(this.hospitalId, {super.key, this.branch});
  final String hospitalId;
  final Branch? branch;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final b = branch;
    return FormPage(
      title: b == null ? 'Add branch' : 'Edit branch',
      fields: [
        Field('name', 'Branch name', initial: b?.name),
        Field('branchCode', 'Branch code', initial: b?.branchCode),
        Field('address', 'Address', initial: b?.address),
        Field('city', 'City', initial: b?.city),
        Field('state', 'State', initial: b?.state),
        Field('country', 'Country', initial: b?.country ?? 'India'),
        Field('phone', 'Contact number', type: FieldType.phone, initial: b?.phone),
        Field('email', 'E-mail', type: FieldType.email, initial: b?.email),
        Field('openingHours', 'Operating hours', initial: b?.openingHours ?? '24 hours'),
        Field('utcOffsetMinutes', 'UTC offset in minutes (India = 330)',
            type: FieldType.number, initial: b?.utcOffsetMinutes ?? 330),
        Field('isActive', 'Active', type: FieldType.toggle, initial: b?.isActive),
      ],
      onSave: (v) => ref.read(catalogProvider).saveBranch(ref.read(meProvider), hospitalId, b?.id,
          {...v, 'utcOffsetMinutes': int.parse(v['utcOffsetMinutes'] as String)}),
    );
  }
}
