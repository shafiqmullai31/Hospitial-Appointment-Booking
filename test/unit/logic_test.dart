import 'package:flutter_test/flutter_test.dart';
import 'package:hospital_app/core/routing/app_router.dart';
import 'package:hospital_app/core/utils/formatters.dart';
import 'package:hospital_app/core/utils/validators.dart';
import 'package:hospital_app/features/appointments/domain/booking_rules.dart';
import 'package:hospital_app/models/models.dart';

void main() {
  final schedule = Schedule.fromMap('s', {
    'dayKey': 0,
    'weekdays': [3], // Wednesday
    'startMinute': 540,
    'endMinute': 600,
    'slotDuration': 15,
    'maxPatientsPerSlot': 2,
    'isActive': true,
  });
  final now = DateTime.utc(2026, 12, 29, 10);

  test('generates slots and counts free seats', () {
    final slots = slotsFor([schedule], 20261230, {540: 2, 555: 1}, utcOffsetMinutes: 330, now: now);
    expect(slots.map((s) => s.minute), [540, 555, 570, 585]);
    expect(slots[0].available, isFalse);
    expect(slots[1].remaining, 1);
    expect(slots[0].startAt, DateTime.utc(2026, 12, 30, 3, 30));
  });

  test('wrong weekday and past times have no slots', () {
    expect(slotsFor([schedule], 20261231, {}, utcOffsetMinutes: 330, now: now), isEmpty);
    expect(slotsFor([schedule], 20261223, {}, utcOffsetMinutes: 330, now: now), isEmpty);
  });

  test('formatting and validation', () {
    expect(formatMinute(0), '12:00 AM');
    expect(formatMinute(13 * 60 + 5), '01:05 PM');
    expect(parseTime('09:15'), 555);
    expect(parseTime('25:00'), isNull);
    expect(Validators.email('a@b.com'), isNull);
    expect(Validators.email('bad'), isNotNull);
  });

  test('route guard', () {
    expect(guard('/super', loading: false, signedIn: false), '/login');
    expect(guard('/super', loading: false, signedIn: true, role: UserRole.patient), '/patient');
    expect(guard('/login', loading: false, signedIn: true, role: UserRole.doctor), '/doctor');
    expect(guard('/patient/search', loading: false, signedIn: true, role: UserRole.patient), isNull);
  });
}
