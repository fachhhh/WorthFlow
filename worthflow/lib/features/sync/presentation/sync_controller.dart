import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/local_finance_store.dart';
import '../../../core/network/api_client.dart';
import '../data/sync_engine.dart';
import '../data/sync_remote_client.dart';
import '../domain/sync_models.dart';

final syncRemoteClientProvider = Provider<SyncRemoteClient>((ref) {
  return DioSyncRemoteClient(ref.watch(dioProvider));
});

final syncEngineProvider = Provider<SyncEngine>((ref) {
  return SyncEngine(
    store: ref.watch(localFinanceStoreProvider),
    remote: ref.watch(syncRemoteClientProvider),
  );
});

class SyncController extends StateNotifier<SyncSummary> {
  SyncController(this._engine) : super(const SyncSummary());

  final SyncEngine _engine;

  Future<void> refreshSummary() async {
    state = await _engine.computeSummary(
      isSyncing: state.isSyncing,
      lastSyncedAt: state.lastSyncedAt,
      lastError: state.lastError,
    );
  }

  Future<void> syncNow({bool pullRemote = true}) async {
    if (state.isSyncing) return;

    state = state.copyWith(isSyncing: true, clearError: true);
    final result = await _engine.processPendingQueue();
    var lastError = result.lastError;

    if (pullRemote) {
      try {
        await _engine.pullRemoteSnapshot();
      } catch (err) {
        lastError ??= err.toString();
      }
    }

    state = await _engine.computeSummary(
      isSyncing: false,
      lastSyncedAt: result.failedCount == 0
          ? DateTime.now().toUtc()
          : state.lastSyncedAt,
      lastError: lastError,
    );
  }
}

final syncControllerProvider =
    StateNotifierProvider<SyncController, SyncSummary>((ref) {
  return SyncController(ref.watch(syncEngineProvider));
});
