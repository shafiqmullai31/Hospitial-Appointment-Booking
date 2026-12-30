import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/validators.dart';
import '../../../core/widgets/form_page.dart';
import '../../../core/widgets/widgets.dart';
import '../../../providers/providers.dart';
import '../../../services/notification_service.dart';

Future<void> signOut(WidgetRef ref) async {
  await NotificationService.instance.cancelAll();
  await ref.read(authRepoProvider).signOut();
}

/// Shown while the session loads, and for accounts that cannot proceed.
class SplashScreen extends ConsumerWidget {
  const SplashScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authUserProvider);
    final profile = ref.watch(profileProvider);
    final user = auth.value;
    final me = profile.value;

    String? problem;
    if (profile.hasError) {
      problem = 'Could not load your profile.';
    } else if (user != null && !profile.isLoading && me == null) {
      problem = 'Your account has no profile yet.';
    } else if (me != null && !me.isActive) {
      problem = 'This account has been deactivated.';
    }

    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 92,
              height: 92,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [scheme.primary, scheme.secondary],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(28),
                boxShadow: [
                  BoxShadow(
                    color: scheme.primary.withValues(alpha: 0.28),
                    blurRadius: 24,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: const Icon(Icons.local_hospital_rounded, size: 48, color: Colors.white),
            ),
            const SizedBox(height: 20),
            Text('MediBook', style: Theme.of(context).textTheme.headlineMedium),
            const SizedBox(height: 6),
            Text(
              'Smart hospital appointments',
              style: TextStyle(fontSize: 14, color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 28),
            if (problem == null)
              const SizedBox.square(dimension: 28, child: CircularProgressIndicator(strokeWidth: 2.8))
            else ...[
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(problem, textAlign: TextAlign.center),
                ),
              ),
              const SizedBox(height: 12),
              if (user != null && me == null && !profile.hasError)
                FilledButton(
                    onPressed: () => Navigator.of(context)
                        .push(MaterialPageRoute<void>(builder: (_) => const _FinishProfile())),
                    child: const Text('Finish patient registration')),
              TextButton(onPressed: () => signOut(ref), child: const Text('Sign out')),
            ],
          ]),
        ),
      ),
    );
  }
}

class _FinishProfile extends ConsumerWidget {
  const _FinishProfile();
  @override
  Widget build(BuildContext context, WidgetRef ref) => FormPage(
        title: 'Your details',
        fields: const [
          Field('name', 'Full name'),
          Field('phone', 'Phone', type: FieldType.phone),
          Field('city', 'City'),
        ],
        onSave: (v) => ref.read(authRepoProvider).createPatientProfile(
            name: v['name'] as String, phone: v['phone'] as String, city: v['city'] as String),
      );
}

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});
  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    await runAction(context, () => ref.read(authRepoProvider).signIn(_email.text, _password.text));
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AppPage(title: 'Sign in', children: [
      const SizedBox(height: 20),
      Center(
        child: Container(
          width: 72,
          height: 72,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [scheme.primary, scheme.secondary],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(22),
            boxShadow: [
              BoxShadow(
                color: scheme.primary.withValues(alpha: 0.22),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: const Icon(Icons.local_hospital_rounded, size: 38, color: Colors.white),
        ),
      ),
      const SizedBox(height: 16),
      Text('Welcome back', textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineMedium),
      const SizedBox(height: 4),
      Text(
        'Sign in to manage appointments and care',
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 14, color: scheme.onSurfaceVariant),
      ),
      const SizedBox(height: 24),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Form(
            key: _form,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              TextFormField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'E-mail',
                    prefixIcon: Icon(Icons.mail_outline_rounded),
                  ),
                  validator: Validators.email),
              const SizedBox(height: 14),
              TextFormField(
                  controller: _password,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Password',
                    prefixIcon: Icon(Icons.lock_outline_rounded),
                  ),
                  validator: Validators.required,
                  onFieldSubmitted: (_) => _login()),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(onPressed: () => context.push('/forgot'), child: const Text('Forgot password?')),
              ),
              const SizedBox(height: 8),
              FilledButton(
                onPressed: _busy ? null : _login,
                child: Text(_busy ? 'Signing in...' : 'Sign in'),
              ),
            ]),
          ),
        ),
      ),
      const SizedBox(height: 8),
      TextButton(onPressed: () => context.push('/register'), child: const Text('New patient? Register')),
    ]);
  }
}

class RegisterScreen extends ConsumerWidget {
  const RegisterScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => FormPage(
        title: 'Patient registration',
        submitLabel: 'Create account',
        success: 'Welcome!',
        fields: const [
          Field('name', 'Full name'),
          Field('email', 'E-mail', type: FieldType.email),
          Field('phone', 'Phone', type: FieldType.phone),
          Field('city', 'City'),
          Field('password', 'Password', type: FieldType.password, validator: Validators.password),
        ],
        onSave: (v) => ref.read(authRepoProvider).registerPatient(
            name: v['name'] as String,
            email: v['email'] as String,
            phone: v['phone'] as String,
            city: v['city'] as String,
            password: v['password'] as String),
      );
}

class ForgotPasswordScreen extends ConsumerWidget {
  const ForgotPasswordScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => FormPage(
        title: 'Reset password',
        submitLabel: 'Send reset link',
        success: 'If the account exists, a reset e-mail has been sent.',
        fields: const [Field('email', 'E-mail', type: FieldType.email)],
        onSave: (v) => ref.read(authRepoProvider).resetPassword(v['email'] as String),
      );
}

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(meProvider);
    void open(Widget page) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
    return AppPage(title: 'My profile', children: [
      Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            InfoRow('Name', me.name),
            InfoRow('E-mail', me.email),
            InfoRow('Phone', me.phone),
            InfoRow('City', me.city),
            InfoRow('Role', me.role.name),
          ]),
        ),
      ),
      const SizedBox(height: 12),
      NavTile(
          'Edit profile',
          Icons.edit,
          () => open(FormPage(
                title: 'Edit profile',
                fields: [
                  Field('name', 'Full name', initial: me.name),
                  Field('phone', 'Phone', type: FieldType.phone, initial: me.phone),
                  Field('city', 'City', initial: me.city, required: false),
                ],
                onSave: (v) => ref.read(catalogProvider).updateUser(me, me, Map.of(v)),
              ))),
      NavTile(
          'Change password',
          Icons.lock_reset,
          () => open(FormPage(
                title: 'Change password',
                success: 'Password changed',
                fields: const [
                  Field('current', 'Current password', type: FieldType.password, validator: Validators.required),
                  Field('next', 'New password', type: FieldType.password, validator: Validators.password),
                ],
                onSave: (v) => ref.read(authRepoProvider).changePassword(v['current'] as String, v['next'] as String),
              ))),
      NavTile('Sign out', Icons.logout, () async {
        if (await confirm(context, 'Sign out?')) await signOut(ref);
      }),
    ]);
  }
}
