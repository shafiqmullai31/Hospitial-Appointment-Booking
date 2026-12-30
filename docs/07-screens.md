# Screens (file under lib/features)

| File | Screens |
|---|---|
| authentication/presentation/auth_screens.dart | Splash, Login, Register, ForgotPassword, Profile |
| notifications/presentation/notification_screen.dart | Notification |
| patient/presentation/browse_screens.dart | PatientHome, HospitalSearch, HospitalDetails, BranchSelection, Department, DoctorList |
| patient/presentation/booking_screens.dart | DoctorDetails, ScheduleSelection, AppointmentBooking, AppointmentConfirmation |
| appointments/presentation/appointment_screens.dart | MyAppointments, AppointmentDetails |
| prescriptions/presentation/prescription_screens.dart | PrescriptionDetails, PatientMedicalHistory |
| doctors/presentation/doctor_screens.dart | DoctorDashboard, DoctorProfile, DoctorAppointmentList, DoctorAppointmentDetails, Consultation, PrescriptionCreation, DoctorSchedule |
| hospital_admin/presentation/hospital_admin_screens.dart | HospitalAdminDashboard, HospitalProfile, HospitalAppointmentManagement, HospitalReports |
| hospital_admin/presentation/manage_screens.dart | DepartmentManagement, DoctorManagement, AddDoctor, DoctorScheduleManagement |
| branches/presentation/branch_screens.dart | BranchManagement, AddBranch |
| super_admin/presentation/super_admin_screens.dart | SuperAdminDashboard, HospitalManagement, AddHospital, AdminHospitalDetails, HospitalAdminManagement, CreateHospitalAdmin, PlatformReports, AuditLog |

`AdminHospitalDetailsScreen` is the super admin's version of "HospitalDetails". Edit forms reuse `FormPage`.
Reusable widgets are in `core/widgets` and `hospitals/presentation/cards.dart`.
