# System architecture

```
Screens (features/*/presentation, core/widgets)
   |  watch / read
Riverpod providers (providers/)
   |
Repositories (features/*/data, services/)  <- domain rules (appointments/domain)
   |
Firebase Auth + Cloud Firestore  <- firestore.rules is the only trusted enforcement
```

- **Feature-first:** each feature owns its screens, data access and pure logic. Shared models are in `models/`.
- **State:** Riverpod streams Firestore snapshots; widgets render loading, error and empty states with `AsyncView`.
- **Navigation:** GoRouter. `guard()` redirects by role; it is convenience, not security.
- **Forms:** `FormPage` provides validation, busy state and error reporting for all create/edit screens.
- **No backend:** staff accounts are created through a second `FirebaseApp`; concurrency is handled
  with transactions plus create-only lock documents.

| Dependency | Purpose |
|---|---|
| firebase_core, firebase_auth, cloud_firestore | Backend |
| flutter_riverpod | State management |
| go_router | Navigation |
| flutter_local_notifications, timezone | On-device reminders |
