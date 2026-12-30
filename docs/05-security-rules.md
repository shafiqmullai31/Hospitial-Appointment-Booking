# Security rules

File: `firebase/firestore.rules`. Tests: `firebase/test/rules.test.js`.

- **Identity:** role and hospital come from `users/{uid}`. No one can change their own role, hospital or branches.
  No rule can create a super admin.
- **Isolation:** staff reads and writes require a matching `hospitalId`. Staff queries must filter by it.
- **Booking:** rules re-check hospital, branch, doctor, schedule, slot alignment, seat number and status,
  and require both lock documents. Locks have no update rule, so a second write to a taken seat fails.
- **Medical records:** prescriptions are readable only by the patient and the writing doctor.
- **Immutability:** prescriptions and audit logs cannot be edited or deleted. Catalog records are deactivated, not deleted.

Publish: `firebase deploy --only firestore:rules` (run the tests first).
