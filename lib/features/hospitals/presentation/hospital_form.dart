import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/form_page.dart';
import '../../../models/models.dart';
import '../../../providers/providers.dart';

/// Super admin: all fields. Hospital admin: everything except name and status.
class HospitalForm extends ConsumerWidget {
  const HospitalForm({super.key, this.hospital, required this.superAdmin});
  final Hospital? hospital;
  final bool superAdmin;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final h = hospital;
    return FormPage(
      title: h == null ? 'Add hospital' : 'Edit hospital',
      fields: [
        if (superAdmin) Field('name', 'Hospital name', initial: h?.name),
        Field('description', 'Description', type: FieldType.multiline, initial: h?.description),
        Field('logoUrl', 'Logo URL (https)', initial: h?.logoUrl, required: false),
        Field('email', 'E-mail', type: FieldType.email, initial: h?.email),
        Field('phone', 'Phone', type: FieldType.phone, initial: h?.phone),
        Field('address', 'Head office address', initial: h?.address),
        Field('city', 'City', initial: h?.city),
        Field('state', 'State', initial: h?.state),
        Field('country', 'Country', initial: h?.country ?? 'India'),
        Field('autoConfirm', 'Confirm bookings automatically', type: FieldType.toggle, initial: h?.autoConfirm ?? false),
        Field('doctorsCanDecide', 'Doctors may approve or reject', type: FieldType.toggle, initial: h?.doctorsCanDecide),
        Field('doctorsManageSchedule', 'Doctors may manage their own schedules',
            type: FieldType.toggle, initial: h?.doctorsManageSchedule ?? false),
        Field('cancelCutoffHours', 'Patient cancel cut-off (hours)',
            type: FieldType.number, initial: h?.cancelCutoffHours ?? 2),
        if (superAdmin) Field('isActive', 'Active', type: FieldType.toggle, initial: h?.isActive),
      ],
      onSave: (v) => ref.read(catalogProvider).saveHospital(ref.read(meProvider), h,
          {...v, 'cancelCutoffHours': int.parse(v['cancelCutoffHours'] as String)}),
    );
  }
}
