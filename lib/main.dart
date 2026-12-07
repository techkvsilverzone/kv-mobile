import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'features/cart/application/cart_controller.dart';
import 'features/notifications/notifications.dart';
import 'features/notifications/push_service.dart';
import 'features/rates/rates_update.dart';
import 'features/store_config/store_config.dart';

void main() {
  runApp(const ProviderScope(child: KvSilverMobileApp()));
}

class KvSilverMobileApp extends ConsumerStatefulWidget {
  const KvSilverMobileApp({super.key});

  @override
  ConsumerState<KvSilverMobileApp> createState() => _KvSilverMobileAppState();
}

class _KvSilverMobileAppState extends ConsumerState<KvSilverMobileApp> {
  // Pick up notifications that arrived while the app was in the background, and today's
  // rates/prices (the admin may have changed the rate since the lists were loaded).
  late final AppLifecycleListener _lifecycle = AppLifecycleListener(onResume: () {
    ref.invalidate(notificationInboxProvider);
    ref.read(refreshPricesProvider)();
  });

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    // Rehydrate the cart from local storage. It cannot come from the server:
    // the server cart drops the selected variant, so local storage is the only
    // place a "30 g" line survives a restart.
    Future.microtask(() => ref.read(cartProvider.notifier).load());
    _lifecycle;
    // A rate refresh from anywhere (resume, pull-to-refresh) that brings a newer update: reprice.
    ref.listenManual<RatesUpdate?>(ratesUpdateProvider, (prev, next) {
      if (prev != null && next != null && prev.key != next.key) ref.read(refreshProductPricesProvider)();
    });
    Future.microtask(() => ref.read(storeConfigProvider.notifier).load());
    Future.microtask(() => ref.read(pushServiceProvider).start(ref.read(appRouterProvider)));
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(appRouterProvider);
    return MaterialApp.router(
      title: 'KV Silver Zone',
      debugShowCheckedModeBanner: false,
      scaffoldMessengerKey: scaffoldMessengerKey,
      theme: AppTheme.light,
      themeMode: ThemeMode.light,
      routerConfig: router,
    );
  }
}
