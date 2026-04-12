import 'package:shared_preferences/shared_preferences.dart';

/// Persists which Google Classroom courses the user has chosen to sync.
///
/// Keys are scoped per userId so multiple accounts on the same device
/// don't interfere with each other.
class SyncPreferencesService {
  static const _prefix = 'synced_courses_';
  static const _initialSyncDonePrefix = 'initial_sync_done_';

  // ── Synced course IDs ────────────────────────────────────────────────────

  /// Returns the set of classroom course IDs the user has previously synced.
  Future<Set<String>> getSyncedCourseIds(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    final list = prefs.getStringList('$_prefix$userId');
    return list?.toSet() ?? {};
  }

  /// Saves the set of classroom course IDs the user wants to keep synced.
  Future<void> saveSyncedCourseIds(
      String userId, Set<String> courseIds) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('$_prefix$userId', courseIds.toList());
  }

  // ── Initial sync flag ────────────────────────────────────────────────────

  /// Whether this user has completed the initial classroom sync.
  Future<bool> hasCompletedInitialSync(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('$_initialSyncDonePrefix$userId') ?? false;
  }

  /// Mark the initial sync as done for this user.
  Future<void> markInitialSyncDone(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('$_initialSyncDonePrefix$userId', true);
  }
}
