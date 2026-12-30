import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/appointments/presentation/appointment_screens.dart';
import '../../features/authentication/presentation/auth_screens.dart';
import '../../features/branches/presentation/branch_screens.dart';
import '../../features/doctors/presentation/doctor_screens.dart';
import '../../features/hospital_admin/presentation/hospital_admin_screens.dart';
import '../../features/hospital_admin/presentation/manage_screens.dart';
import '../../features/notifications/presentation/notification_screen.dart';
import '../../features/patient/presentation/booking_screens.dart';
import '../../features/patient/presentation/browse_screens.dart';
import '../../features/prescriptions/presentation/prescription_screens.dart';
import '../../features/super_admin/presentation/super_admin_screens.dart';
import '../../models/models.dart';
import '../../providers/providers.dart';

String homeFor(UserRole role) => switch (role) {
      UserRole.superAdmin => '/super',
      UserRole.hospitalAdmin => '/hadmin',
      UserRole.doctor => '/doctor',
      UserRole.patient => '/patient',
    };

const _publicPaths = ['/login', '/register', '/forgot'];
const _rolePrefixes = ['/super', '/hadmin', '/doctor', '/patient'];

/// Pure guard so it can be unit tested. UI convenience only: data is protected
/// by firestore.rules.
String? guard(String location, {required bool loading, required bool signedIn, UserRole? role}) {
  if (loading) return location == '/splash' ? null : '/splash';
  if (!signedIn) return _publicPaths.contains(location) ? null : '/login';
  if (role == null) return location == '/splash' ? null : '/splash';
  if (location == '/splash' || _publicPaths.contains(location)) return homeFor(role);
  for (final prefix in _rolePrefixes) {
    final inArea = location == prefix || location.startsWith('$prefix/');
    if (inArea && prefix != homeFor(role)) return homeFor(role);
  }
  return null;
}

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier(0);
  ref.listen(authUserProvider, (_, _) => refresh.value++);
  ref.listen(profileProvider, (_, _) => refresh.value++);
  ref.onDispose(refresh.dispose);

  GoRoute route(String path, Widget Function(GoRouterState s) build) =>
      GoRoute(path: path, builder: (_, s) => build(s));
  String p(GoRouterState s, String key) => s.pathParameters[key]!;

  return GoRouter(
    initialLocation: '/splash',
    refreshListenable: refresh,
    redirect: (context, state) {
      final auth = ref.read(authUserProvider);
      final profile = ref.read(profileProvider);
      final me = profile.value;
      return guard(
        state.matchedLocation,
        loading: auth.isLoading || (auth.value != null && profile.isLoading),
        signedIn: auth.value != null,
        role: me != null && me.isActive && me.uid == auth.value?.uid ? me.role : null,
      );
    },
    routes: [
      route('/splash', (_) => const SplashScreen()),
      route('/login', (_) => const LoginScreen()),
      route('/register', (_) => const RegisterScreen()),
      route('/forgot', (_) => const ForgotPasswordScreen()),
      route('/profile', (_) => const ProfileScreen()),
      route('/notifications', (_) => const NotificationScreen()),
      route('/appointment/:id', (s) => AppointmentDetailsScreen(p(s, 'id'))),
      route('/prescription/:id', (s) => PrescriptionDetailsScreen(p(s, 'id'))),

      route('/patient', (_) => const PatientHomeScreen()),
      route('/patient/search', (s) => HospitalSearchScreen(initialQuery: s.uri.queryParameters['q'] ?? '')),
      route('/patient/appointments', (_) => const MyAppointmentsScreen()),
      route('/patient/history', (_) => const PatientMedicalHistoryScreen()),
      route('/patient/hospital/:hid', (s) => HospitalDetailsScreen(p(s, 'hid'))),
      route('/patient/hospital/:hid/branches', (s) => BranchSelectionScreen(p(s, 'hid'))),
      route('/patient/hospital/:hid/branch/:bid', (s) => DepartmentScreen(p(s, 'hid'), p(s, 'bid'))),
      route('/patient/hospital/:hid/branch/:bid/doctors',
          (s) => DoctorListScreen(p(s, 'hid'), p(s, 'bid'), departmentId: s.uri.queryParameters['dept'])),
      route('/patient/doctor/:did/:bid', (s) => DoctorDetailsScreen(p(s, 'did'), p(s, 'bid'))),
      route('/patient/doctor/:did/:bid/schedule', (s) => ScheduleSelectionScreen(p(s, 'did'), p(s, 'bid'))),
      route(
          '/patient/doctor/:did/:bid/book',
          (s) => AppointmentBookingScreen(p(s, 'did'), p(s, 'bid'),
              dayKey: int.parse(s.uri.queryParameters['day']!),
              minute: int.parse(s.uri.queryParameters['minute']!))),
      route('/patient/confirmation/:id', (s) => AppointmentConfirmationScreen(p(s, 'id'))),

      route('/doctor', (_) => const DoctorDashboard()),
      route('/doctor/profile', (_) => const DoctorProfileScreen()),
      route('/doctor/appointments', (_) => const DoctorAppointmentListScreen()),
      route('/doctor/schedule', (_) => const DoctorScheduleScreen()),
      route('/doctor/appointment/:id', (s) => DoctorAppointmentDetailsScreen(p(s, 'id'))),
      route('/doctor/consult/:id', (s) => ConsultationScreen(p(s, 'id'))),
      route(
          '/doctor/prescribe/:id',
          (s) => s.extra is ConsultationDraft
              ? PrescriptionCreationScreen(p(s, 'id'), s.extra! as ConsultationDraft)
              : ConsultationScreen(p(s, 'id'))),

      route('/hadmin', (_) => const HospitalAdminDashboard()),
      route('/hadmin/profile', (_) => const HospitalProfileScreen()),
      route('/hadmin/branches',
          (_) => BranchManagementScreen(ref.read(meProvider).hospitalId!)),
      route('/hadmin/departments', (_) => const DepartmentManagementScreen()),
      route('/hadmin/doctors', (_) => const DoctorManagementScreen()),
      route('/hadmin/appointments', (_) => const HospitalAppointmentManagementScreen()),
      route('/hadmin/reports', (_) => const HospitalReportsScreen()),

      route('/super', (_) => const SuperAdminDashboard()),
      route('/super/hospitals', (_) => const HospitalManagementScreen()),
      route('/super/admins', (_) => const HospitalAdminManagementScreen()),
      route('/super/users', (_) => const UserManagementScreen()),
      route('/super/reports', (_) => const PlatformReportsScreen()),
      route('/super/audit', (_) => const AuditLogScreen()),
    ],
  );
});
