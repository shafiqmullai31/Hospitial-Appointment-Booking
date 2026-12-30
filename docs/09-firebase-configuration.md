# Firebase configuration (Spark plan)

1. Console: create a project. Stay on **Spark**.
2. **Authentication > Sign-in method:** enable Email/Password.
3. **Firestore Database:** create in production mode (for India, `asia-south1`).
4. Install tools and connect the app:
   ```bash
   npm install -g firebase-tools
   dart pub global activate flutterfire_cli
   firebase login
   flutterfire configure            # overwrites lib/firebase_options.dart
   firebase deploy --only firestore --project <your-project-id>
   ```
5. `flutter run` (without `USE_EMULATORS`).

## Create the first super admin
1. **Authentication > Users > Add user.** E-mail and a strong temporary password, typed only in the Console.
2. Copy the new user's UID.
3. **Firestore > users > Add document**, document ID = that UID:

| Field | Type | Value |
|---|---|---|
| uid | string | the UID |
| name | string | App Support |
| email | string | the same e-mail |
| phone, city | string | empty |
| role | string | superAdmin |
| hospitalId | null | |
| assignedBranchIds | array | empty |
| isActive | boolean | true |

4. Sign in and change the password (Account > Change password).

**About `superadmin@hospitals.com`:** unless you own the domain `hospitals.com`, you cannot receive its
password-reset mail, and whoever does own it could reset this account. For any real project, use an
e-mail address you control. Never reuse a short temporary password outside local testing.

## Staff accounts
The app creates them and Firebase e-mails a password set-up link, so use real inboxes.
If in-app creation ever fails: add the user in the Console, then add `users/{uid}` (role, hospitalId)
and for doctors also `doctors/{uid}`, using the fields in document 4.

## Not used on purpose
Cloud Functions, Cloud Storage, paid APIs. Push messaging would need a trusted server to send it.
Free quotas change; check the current limits on the Firebase pricing page.
