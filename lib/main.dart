import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/supabase/supabase_config.dart';
import 'core/theme/forge_theme.dart';
import 'core/router/app_router.dart';
import 'providers/theme_provider.dart';
import 'providers/app_preferences_provider.dart';
import 'services/push_notification_service.dart';
import 'widgets/biometric_gate.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Lock to portrait only
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  // Dark system UI to match FORGE theme
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: ForgeTheme.background,
    systemNavigationBarIconBrightness: Brightness.light,
  ));

  // Initialize Supabase backend
  await SupabaseConfig.init();

  // Initialize local notification channel (foreground in-app alerts)
  await PushNotificationService.instance.init();

  runApp(const ProviderScope(child: ForgeApp()));
}

class ForgeApp extends ConsumerWidget {
  const ForgeApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    final themeMode = ref.watch(themeModeProvider);
    final textScale = ref.watch(appPreferencesProvider.select((p) => p.textScale));

    return MaterialApp.router(
      title: 'FORGE — Stronger Together',
      debugShowCheckedModeBanner: false,
      theme: ForgeTheme.light(),
      darkTheme: ForgeTheme.dark(),
      themeMode: themeMode,
      routerConfig: router,
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        return MediaQuery(
          data: mq.copyWith(textScaler: TextScaler.linear(textScale)),
          child: BiometricGate(
            child: child ?? const SizedBox.shrink(),
          ),
        );
      },
    );
  }
}
