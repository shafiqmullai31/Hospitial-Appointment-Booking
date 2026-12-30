import '../../../core/utils/formatters.dart';
import '../../../models/models.dart';

class Slot {
  const Slot(this.schedule, this.minute, this.startAt, this.remaining);
  final Schedule schedule;
  final int minute;
  final DateTime startAt; // real instant (UTC)
  final int remaining;
  bool get available => remaining > 0;
}

/// Wall-clock time at a branch -> real UTC instant.
DateTime instantFor(int dayKey, int minute, int utcOffsetMinutes) =>
    dateOfKey(dayKey).add(Duration(minutes: minute - utcOffsetMinutes));

DateTime branchNow(int utcOffsetMinutes, [DateTime? now]) =>
    (now ?? DateTime.now()).toUtc().add(Duration(minutes: utcOffsetMinutes));

/// Bookable slots of one day. [taken] maps minute -> seats already booked.
/// Security Rules re-check all of this; this is only for display.
List<Slot> slotsFor(List<Schedule> schedules, int dayKey, Map<int, int> taken,
    {required int utcOffsetMinutes, DateTime? now}) {
  final current = (now ?? DateTime.now()).toUtc();
  final weekday = dateOfKey(dayKey).weekday;
  final slots = <int, Slot>{};
  for (final s in schedules) {
    final matches = s.dayKey == dayKey || (s.dayKey == 0 && s.weekdays.contains(weekday));
    if (!s.isActive || !matches || s.slotDuration <= 0) continue;
    for (var m = s.startMinute; m + s.slotDuration <= s.endMinute; m += s.slotDuration) {
      final start = instantFor(dayKey, m, utcOffsetMinutes);
      if (!start.isAfter(current)) continue;
      final left = s.capacity - (taken[m] ?? 0);
      slots[m] = Slot(s, m, start, left < 0 ? 0 : left);
    }
  }
  return slots.values.toList()..sort((a, b) => a.minute.compareTo(b.minute));
}

bool patientCanCancel(Appointment a, int cutoffHours, [DateTime? now]) =>
    a.isOpen && a.startAt.isAfter((now ?? DateTime.now()).add(Duration(hours: cutoffHours)));

/// Status changes each role may make (mirrors firestore.rules).
List<AppointmentStatus> nextStatuses(Appointment a, UserRole role, {bool doctorsCanDecide = true}) {
  const pending = AppointmentStatus.pending, confirmed = AppointmentStatus.confirmed;
  if (role == UserRole.hospitalAdmin) {
    if (a.status == pending) return [confirmed, AppointmentStatus.rejected, AppointmentStatus.cancelled];
    if (a.status == confirmed) return [AppointmentStatus.cancelled];
  }
  if (role == UserRole.doctor && a.status == pending && doctorsCanDecide) {
    return [confirmed, AppointmentStatus.rejected];
  }
  return const [];
}
