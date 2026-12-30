import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/widgets/widgets.dart';
import '../../../models/models.dart';
import '../../../providers/providers.dart';

final notificationsProvider = StreamProvider.autoDispose<List<AppNotification>>((ref) {
  final me = ref.watch(profileProvider).value;
  if (me == null) return Stream.value(const []);
  return ref
      .watch(firestoreProvider)
      .col('notifications')
      .where('userId', isEqualTo: me.uid)
      .snapshots()
      .map((s) => s.docs.map(AppNotification.fromDoc).toList()..sort((a, b) => b.createdAt.compareTo(a.createdAt)));
});

class NotificationButton extends ConsumerWidget {
  const NotificationButton({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread = ref.watch(notificationsProvider).value?.where((n) => !n.isRead).length ?? 0;
    return IconButton(
      tooltip: 'Notifications',
      onPressed: () => context.push('/notifications'),
      icon: Badge(isLabelVisible: unread > 0, label: Text('$unread'), child: const Icon(Icons.notifications_outlined)),
    );
  }
}

class NotificationScreen extends ConsumerWidget {
  const NotificationScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(meProvider);
    return AppPage(title: 'Notifications', children: [
      AsyncView(ref.watch(notificationsProvider), builder: (items) {
        if (items.isEmpty) return const EmptyStateWidget('No notifications yet');
        return Column(children: [
          for (final n in items)
            Card(
              child: ListTile(
                leading: Icon(n.isRead ? Icons.notifications_none : Icons.notifications_active),
                title: Text(n.title),
                subtitle: Text(n.message),
                onTap: () {
                  if (!n.isRead) {
                    ref.read(firestoreProvider).col('notifications').doc(n.id).update({'isRead': true});
                  }
                  context.push(me.role == UserRole.doctor
                      ? '/doctor/appointment/${n.referenceId}'
                      : '/appointment/${n.referenceId}');
                },
              ),
            ),
        ]);
      }),
    ]);
  }
}
