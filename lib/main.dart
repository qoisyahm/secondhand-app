import 'package:flutter/services.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/theme.dart';
import 'data/repository.dart';
import 'ui/start.dart';

/// Pilihan tema di Pengaturan: Ikuti sistem / Terang / Gelap (App.kt).
class AppTheme {
  static const options = [('Ikuti sistem', ThemeMode.system), ('Terang', ThemeMode.light), ('Gelap', ThemeMode.dark)];
  static final mode = ValueNotifier(ThemeMode.system);
  static void load() => mode.value = ThemeMode.values[Repo.I.prefs.getInt('theme_mode') ?? 0];
  static void set(ThemeMode m) { mode.value = m; Repo.I.prefs.setInt('theme_mode', m.index); }
  static String get label => options.firstWhere((o) => o.$2 == mode.value).$1;
}

final navKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  await Supabase.initialize(url: Repo.supabaseUrl, anonKey: Repo.anonKey);
  await initializeDateFormatting('id');
  await Repo.I.init();
  AppTheme.load();
  runApp(const SecondhandApp());
}

class SecondhandApp extends StatelessWidget {
  const SecondhandApp({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: AppTheme.mode,
        builder: (_, mode, __) => MaterialApp(
          title: 'Secondhand',
          debugShowCheckedModeBanner: false,
          navigatorKey: navKey,
          themeMode: mode,
          theme: buildTheme(Brightness.light),
          darkTheme: buildTheme(Brightness.dark),
          themeAnimationDuration: Duration.zero,
          // Versi Kotlin tidak ikut menebalkan font kustom (Inter/Archivo) saat "Teks tebal" sistem aktif;
          // samakan supaya tampilannya identik. Skala ukuran teks sistem tetap diikuti.
          builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(boldText: false), child: child!),
          home: const SplashScreen(),
        ),
      );
}
