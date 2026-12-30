# MediBook: Smart Hospital Appointment and Patient Management

Flutter + Firebase (Spark plan). Multiple hospitals, branches, doctors and patients; four roles.

**Status:** all ten phases are written. The code has **not** been compiled or run, and the
security rules and tests have **not** been executed. Follow the steps below and treat the first
run as part of development.

## Quick start (local emulators, no Firebase project needed)

Needs: Flutter (current stable, Dart 3.10+), Python 3, Node 20+, Java 21+, an Android emulator or Chrome.

```bash
python tool/setup.py          # creates android/ios/web folders, patches Android, pub get
flutter analyze
flutter test

cd firebase/test
npm install
npm test                      # security rules tests
npx firebase emulators:start --config ../../firebase.json --project demo-hospital
```

In a second terminal:

```bash
cd firebase/test
SEED_PASSWORD='pick-one' npm run seed       # PowerShell: $env:SEED_PASSWORD='pick-one'; npm run seed
cd ../..
flutter run --dart-define=USE_EMULATORS=true
```

Physical phone: add `--dart-define=EMULATOR_HOST=<your computer's LAN IP>`.

Seeded logins (password = your `SEED_PASSWORD`): `superadmin@hospitals.com`, `admin@apollo.test`,
`admin@miot.test`, `doctor@apollo.test`, `doctor@miot.test`, `patient@example.test`.
In the emulator, password set-up links for new staff are printed in the emulator terminal.

## Real Firebase project
See [docs/09-firebase-configuration.md](docs/09-firebase-configuration.md).

## Documents
[Architecture](docs/02-architecture.md) · [Workflow](docs/03-workflow.md) ·
[Database](docs/04-database.md) · [Security rules](docs/05-security-rules.md) ·
[Permissions](docs/06-permissions.md) · [Screens](docs/07-screens.md) ·
[Installation](docs/08-installation.md) · [Firebase setup](docs/09-firebase-configuration.md) ·
[Test cases](docs/10-test-cases.md) · [Report outline](docs/11-report-outline.md)
(this README is document 1)

## Feature checklist
Implemented (unverified until you run it): authentication and role redirect, super admin,
hospital admin, doctor provisioning, patient search and booking, slot locking, cancellation,
consultation and prescriptions, in-app notifications, local reminders, reports, audit log,
light/dark theme, rules and tests.

Remaining: compile and test on your machine; app logo and icon; automatic push (needs a trusted
backend); file uploads (Cloud Storage needs the Blaze plan); App Check; pagination.

## Known limitations
- No server: audit logs and notifications are written by the app. Rules stop forging another
  user's identity, but a modified client could skip writing them.
- No rate limit: one patient could book many different slots.
- Deactivating a user blocks their data access but does not delete the Auth login.
- A doctor sees past prescriptions they wrote themselves, not those of other doctors.
- A doctor can be assigned to at most 5 branches (rules validate each one).
- Deactivating a hospital, branch or doctor stops new bookings; existing ones are not cancelled automatically.
- Dashboards load all matching appointments, which uses Spark read quota as data grows.
- E-mail verification is not enforced.
