import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/db/app_database.dart';
import '../data/repositories/trip_repository.dart';
import '../domain/backup/backup_models.dart';
import '../domain/engine/accounting_engine.dart';
import '../domain/models/accounting_models.dart';

final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase.defaults();
  ref.onDispose(db.close);
  return db;
});

final tripRepositoryProvider = Provider<TripRepository>((ref) {
  return TripRepository(ref.watch(appDatabaseProvider));
});

final prefsStreamProvider = StreamProvider<AppPref?>((ref) {
  return ref.watch(tripRepositoryProvider).watchPrefs();
});

final themeModeProvider = Provider<ThemeMode>((ref) {
  final prefs = ref.watch(prefsStreamProvider).value;
  return switch (prefs?.themeMode) {
    'light' => ThemeMode.light,
    'dark' => ThemeMode.dark,
    _ => ThemeMode.system,
  };
});

final allTripBundlesProvider = StreamProvider<List<TripBackupBundle>>((ref) {
  return ref.watch(tripRepositoryProvider).watchAllTripBundles();
});

final tripBundleProvider =
    StreamProvider.family<TripBackupBundle?, String>((ref, tripId) {
  return ref.watch(tripRepositoryProvider).watchTripBundle(tripId);
});

final tripSummaryProvider =
    Provider.family<TripAccountingSummary?, String>((ref, tripId) {
  final bundle = ref.watch(tripBundleProvider(tripId)).value;
  if (bundle == null) return null;
  return AccountingEngine.computeSummary(
    trip: bundle.trip,
    members: bundle.members,
    expenses: bundle.expenses,
    settlements: bundle.settlements,
  );
});
