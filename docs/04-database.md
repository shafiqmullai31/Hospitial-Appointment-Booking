# Firestore structure

All collections are top level. Every staff-visible record carries `hospitalId`.

| Collection (ID) | Main fields |
|---|---|
| hospitals | name, slug, logoUrl, description, contact and address, isActive, autoConfirm, doctorsCanDecide, doctorsManageSchedule, cancelCutoffHours, createdBy |
| branches | hospitalId, name, branchCode, address, contact, openingHours, utcOffsetMinutes, isActive |
| departments | hospitalId, branchId, name, description, isActive |
| users (Auth UID) | uid, name, email, phone, city, role, hospitalId, assignedBranchIds, isActive |
| doctors (Auth UID) | hospitalId, name, qualification, specialization, experience, consultationFee, branchIds, departmentIds, profileImageUrl, isActive |
| schedules | hospitalId, branchId, doctorId, weekdays or dayKey, startMinute, endMinute, slotDuration, maxPatientsPerSlot, isActive |
| appointments | patient/hospital/branch/doctor ids and names, departmentId, scheduleId, dayKey, minute, seat, startAt, appointmentType, reason, status, slotLockId, patientLockId |
| slotLocks (`doctor_day_minute_seat`) | appointmentId, hospitalId, doctorId, dayKey, minute |
| patientLocks (`patient_day_minute`) | appointmentId, patientId |
| prescriptions (appointment ID) | ids and names, diagnosis, medicines[], dosageInstructions, doctorNotes, followUpDate |
| notifications | userId, hospitalId, title, message, type, referenceId, isRead |
| auditLogs | actorUid, actorRole, hospitalId, action, entityType, entityId, timestamp |

Differences from the brief, and why:
- Doctor e-mail and phone stay in the private `users` document, because patients can read `doctors`.
- Consultation notes live in `prescriptions`, so hospital admins cannot read them.
- A branch's departments come from the `departments` collection, avoiding a duplicate list.
- `dayKey` is an integer `yyyymmdd`; `dayKey = 0` means a weekly session.

Queries use equality filters only (audit log uses a single-field sort), so no composite indexes are needed.
