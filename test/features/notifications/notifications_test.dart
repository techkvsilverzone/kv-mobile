import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:dio/dio.dart';
import 'package:kv_silver_mobile/core/api/api_client.dart';
import 'package:kv_silver_mobile/features/notifications/notifications.dart';
import 'package:kv_silver_mobile/features/notifications/notifications_screen.dart';
import 'package:kv_silver_mobile/features/rates/rates_update.dart';

class _FakeRepo extends NotificationRepository {
  _FakeRepo(this.inbox) : super(ApiClient(Dio()));
  NotificationInbox inbox;
  final read = <String>[];
  @override
  Future<NotificationInbox> fetch() async => inbox;
  @override
  Future<void> markRead(String id) async => read.add(id);
}

void main() {
  test('maps the storefront order path to the app order screen', () {
    expect(appRouteFor('/order/42'), '/orders/42');
    expect(appRouteFor('/savings-scheme/passbook/SLV-1'), '/savings-scheme/passbook/SLV-1');
  });

  test('relative times', () {
    final now = DateTime(2026, 10, 31, 12);
    expect(relativeTime(now.subtract(const Duration(seconds: 20)), now), 'Just now');
    expect(relativeTime(now.subtract(const Duration(minutes: 5)), now), '5m ago');
    expect(relativeTime(now.subtract(const Duration(hours: 3)), now), '3h ago');
    expect(relativeTime(now.subtract(const Duration(hours: 30)), now), 'Yesterday');
    expect(relativeTime(DateTime(2026, 10, 12), now), '12 Oct 2026');
  });

  test('parses the inbox and treats an empty route as none', () {
    final n = AppNotification.fromJson(
        {'_id': '5', 'kind': 'order', 'title': 'Order shipped', 'body': 'On its way', 'route': '', 'read': false});
    expect(n.route, isNull);
    expect(n.read, isFalse);
  });

  testWidgets('tapping an unread notification marks it read and opens its page', (tester) async {
    final repo = _FakeRepo(NotificationInbox(unreadCount: 1, notifications: [
      AppNotification.fromJson({
        '_id': '9', 'kind': 'order', 'title': 'Order shipped', 'body': 'Your order #000042 is on its way.',
        'route': '/order/42', 'read': false, 'createdAt': DateTime.now().toIso8601String(),
      }),
    ]));
    final router = GoRouter(initialLocation: '/notifications', routes: [
      GoRoute(path: '/notifications', builder: (_, __) => const NotificationsScreen()),
      GoRoute(path: '/orders/:id', builder: (_, s) => Scaffold(body: Text('ORDER ${s.pathParameters['id']}'))),
    ]);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        notificationRepositoryProvider.overrideWithValue(repo),
        notificationInboxProvider.overrideWith((ref) => ref.watch(notificationRepositoryProvider).fetch()),
      ],
      child: MaterialApp.router(routerConfig: router),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Mark all read'), findsOneWidget);
    await tester.tap(find.text('Order shipped'));
    await tester.pumpAndSettle();
    expect(repo.read, ['9']);
    expect(find.text('ORDER 42'), findsOneWidget);
  });

  test('RATES_UPDATED is a rates update in any case; other kinds are not', () {
    AppNotification kind(String k) => AppNotification.fromJson({'_id': '1', 'kind': k, 'title': 't'});
    expect(kind('RATES_UPDATED').isRatesUpdate, isTrue);
    expect(kind('rates_updated').isRatesUpdate, isTrue);
    expect(kind('order').isRatesUpdate, isFalse);
    expect(kind('something_new').isRatesUpdate, isFalse);
  });

  testWidgets('a rates notification refreshes prices and opens the shop; unknown kinds still open their page',
      (tester) async {
    var refreshed = 0;
    final now = DateTime.now().toIso8601String();
    final repo = _FakeRepo(NotificationInbox(unreadCount: 0, notifications: [
      AppNotification.fromJson({
        '_id': '1', 'kind': 'RATES_UPDATED', 'title': "Today's rates are updated", 'body': 'Silver ₹112/g',
        'read': true, 'createdAt': now,
      }),
      AppNotification.fromJson(
          {'_id': '2', 'kind': 'brand_new_kind', 'title': 'Something new', 'route': '/offers', 'read': true, 'createdAt': now}),
    ]));
    final router = GoRouter(initialLocation: '/notifications', routes: [
      GoRoute(path: '/notifications', builder: (_, __) => const NotificationsScreen()),
      GoRoute(path: '/shop', builder: (_, __) => const Scaffold(body: Text('SHOP'))),
      GoRoute(path: '/offers', builder: (_, __) => const Scaffold(body: Text('OFFERS'))),
    ]);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        notificationRepositoryProvider.overrideWithValue(repo),
        notificationInboxProvider.overrideWith((ref) => ref.watch(notificationRepositoryProvider).fetch()),
        refreshPricesProvider.overrideWithValue(() => refreshed++),
      ],
      child: MaterialApp.router(routerConfig: router),
    ));
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.show_chart_rounded), findsOneWidget);
    expect(find.byIcon(Icons.notifications_none_rounded), findsOneWidget);
    await tester.tap(find.text('Something new'));
    await tester.pumpAndSettle();
    expect(find.text('OFFERS'), findsOneWidget);
    expect(refreshed, 0);

    router.go('/notifications');
    await tester.pumpAndSettle();
    await tester.tap(find.text("Today's rates are updated"));
    await tester.pumpAndSettle();
    expect(refreshed, 1);
    expect(find.text('SHOP'), findsOneWidget);
  });
}
