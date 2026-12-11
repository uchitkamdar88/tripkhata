import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'app/router.dart';
import 'core/theme/tripkhata_theme.dart';
import 'data/db/app_database.dart';
import 'data/repositories/trip_repository.dart';
import 'state/app_providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final db = AppDatabase.defaults();
  final repo = TripRepository(db);
  final prefs = await repo.getPrefs();
  final hasProfile = prefs?.profileName?.trim().isNotEmpty ?? false;

  runApp(
    ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
      ],
      child: TripKhataApp(hasProfile: hasProfile),
    ),
  );
}

class TripKhataApp extends ConsumerStatefulWidget {
  const TripKhataApp({super.key, required this.hasProfile});

  final bool hasProfile;

  @override
  ConsumerState<TripKhataApp> createState() => _TripKhataAppState();
}

class _TripKhataAppState extends ConsumerState<TripKhataApp> {
  late final GoRouter _router = createAppRouter(hasProfile: widget.hasProfile);

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final themeMode = ref.watch(themeModeProvider);

    return MaterialApp.router(
      title: 'TripKhata',
      debugShowCheckedModeBanner: false,
      theme: TripKhataTheme.light(),
      darkTheme: TripKhataTheme.dark(),
      themeMode: themeMode,
      routerConfig: _router,
    );
  }
}
