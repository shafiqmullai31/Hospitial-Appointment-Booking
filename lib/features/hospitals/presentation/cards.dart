import 'package:flutter/material.dart';

import '../../../core/widgets/widgets.dart';
import '../../../models/models.dart';

/// Image from an https URL (Cloud Storage needs the Blaze plan), else an icon.
class NetworkAvatar extends StatelessWidget {
  const NetworkAvatar(this.url, this.icon, {super.key});
  final String url;
  final IconData icon;
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final hasImage = url.startsWith('https://');
    return CircleAvatar(
      radius: 23,
      backgroundColor: scheme.primary.withValues(alpha: 0.1),
      foregroundColor: scheme.primary,
      foregroundImage: hasImage ? NetworkImage(url) : null,
      onForegroundImageError: hasImage ? (_, _) {} : null,
      child: Icon(icon, size: 22),
    );
  }
}

class _PillBadge extends StatelessWidget {
  const _PillBadge(this.label, this.color, {this.dot = false});
  final String label;
  final Color color;
  final bool dot;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (dot) ...[
              Container(width: 6, height: 6, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
              const SizedBox(width: 6),
            ],
            Text(label, style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 12)),
          ],
        ),
      );
}

class HospitalCard extends StatelessWidget {
  const HospitalCard(this.hospital, {super.key, this.subtitle, this.onTap});
  final Hospital hospital;
  final String? subtitle;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Card(
        child: ListTile(
          leading: NetworkAvatar(hospital.logoUrl, Icons.local_hospital_rounded),
          title: Text(hospital.name),
          subtitle: Text([
            if (hospital.description.isNotEmpty) hospital.description,
            subtitle ?? hospital.city,
          ].join('\n')),
          isThreeLine: hospital.description.isNotEmpty,
          trailing: _PillBadge(
            hospital.isActive ? 'Active' : 'Inactive',
            hospital.isActive ? const Color(0xFF0D9488) : const Color(0xFF64748B),
            dot: true,
          ),
          onTap: onTap,
        ),
      );
}

class BranchCard extends StatelessWidget {
  const BranchCard(this.branch, {super.key, this.onTap});
  final Branch branch;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: ListTile(
        leading: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: scheme.secondary.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(13),
          ),
          child: Icon(Icons.apartment_rounded, color: scheme.secondary, size: 22),
        ),
        title: Text(branch.name),
        subtitle: Text('${branch.address}, ${branch.city}\n${branch.openingHours}'),
        isThreeLine: true,
        trailing: branch.isActive
            ? Icon(Icons.chevron_right_rounded, color: scheme.onSurfaceVariant)
            : const _PillBadge('Inactive', Color(0xFF64748B), dot: true),
        onTap: onTap,
      ),
    );
  }
}

class DutyBadge extends StatelessWidget {
  const DutyBadge(this.onDuty, {super.key});
  final bool onDuty;
  @override
  Widget build(BuildContext context) => _PillBadge(
        onDuty ? 'In duty' : 'Off duty',
        onDuty ? const Color(0xFF0D9488) : const Color(0xFF64748B),
        dot: true,
      );
}

class DoctorCard extends StatelessWidget {
  const DoctorCard(this.doctor, {super.key, this.branchLabel, this.onTap});
  final Doctor doctor;
  final String? branchLabel;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final qualification = doctor.qualification.trim().isEmpty ? 'Not mentioned' : doctor.qualification.trim();
    final details = [
      if (doctor.specialization.trim().isNotEmpty) doctor.specialization.trim(),
      'Qualification: $qualification',
      if (branchLabel != null && branchLabel!.trim().isNotEmpty) 'Branch: ${branchLabel!.trim()}',
      if (!doctor.isActive) 'Inactive',
    ];
    return Card(
      child: ListTile(
        leading: NetworkAvatar(doctor.profileImageUrl, Icons.person_rounded),
        title: Text(doctor.name),
        subtitle: Text(details.join('\n')),
        isThreeLine: details.length >= 2,
        trailing: doctor.isActive ? DutyBadge(doctor.isOnDuty) : const _PillBadge('Inactive', Color(0xFF64748B)),
        onTap: onTap,
      ),
    );
  }
}

class AppointmentCard extends StatelessWidget {
  const AppointmentCard(this.appointment, {super.key, this.showPatient = false, this.onTap});
  final Appointment appointment;
  final bool showPatient;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: ListTile(
        leading: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: scheme.primary.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(13),
          ),
          child: Icon(Icons.event_rounded, color: scheme.primary, size: 22),
        ),
        title: Text(showPatient ? appointment.patientName : appointment.doctorName),
        subtitle: Text(
          '${appointment.whenLabel}\n${showPatient ? '${appointment.doctorName} • ' : ''}${appointment.branchName}',
        ),
        isThreeLine: true,
        trailing: StatusBadge(appointment.status),
        onTap: onTap,
      ),
    );
  }
}

class ScheduleSlotCard extends StatelessWidget {
  const ScheduleSlotCard({super.key, required this.label, required this.enabled, required this.onTap});
  final String label;
  final bool enabled;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => OutlinedButton(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(104, 44),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
        onPressed: enabled ? onTap : null,
        child: Text(label),
      );
}
