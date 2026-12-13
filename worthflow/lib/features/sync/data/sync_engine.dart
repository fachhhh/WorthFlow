import 'dart:convert';

import '../../../core/database/local_finance_store.dart';
import '../domain/sync_models.dart';
import 'sync_remote_client.dart';

class SyncRunResult {
  const SyncRunResult({
    required this.processedCount,
    required this.failedCount,
    this.lastError,
  });

  final int processedCount;
  final int failedCount;
  final String? lastError;
}

class SyncEngine {
  SyncEngine({
    required this.store,
    required this.remote,
    this.maxRetries = 5,
  });

  final LocalFinanceStore store;
  final SyncRemoteClient remote;
  final int maxRetries;

  Future<SyncRunResult> processPendingQueue() async {
    final queue = await store.listActionableQueue(maxRetries: maxRetries);
    var processed = 0;
    var failed = 0;
    String? lastError;

    for (final entry in queue) {
      final now = DateTime.now().toUtc();
      await store.updateQueueEntry(
        entry.copyWith(status: SyncQueueStatus.processing, updatedAt: now),
      );

      final localTx = entry.entityType == 'TRANSACTION'
          ? await store.getTransactionById(entry.entityId)
          : null;
      if (localTx != null) {
        await store.upsertTransaction(
          localTx.copyWith(syncStatus: EntitySyncStatus.syncing),
        );
      }

      try {
        if (entry.entityType == 'TRANSACTION') {
          await _syncTransactionEntry(entry);
        }

        await store.updateQueueEntry(
          entry.copyWith(
            status: SyncQueueStatus.success,
            clearError: true,
            updatedAt: DateTime.now().toUtc(),
          ),
        );
        processed++;
      } catch (err) {
        failed++;
        lastError = err.toString();
        await store.updateQueueEntry(
          entry.copyWith(
            status: SyncQueueStatus.failed,
            retryCount: entry.retryCount + 1,
            lastError: lastError,
            updatedAt: DateTime.now().toUtc(),
          ),
        );
        final txAfterError = entry.entityType == 'TRANSACTION'
            ? await store.getTransactionById(entry.entityId)
            : null;
        if (txAfterError != null) {
          await store.upsertTransaction(
            txAfterError.copyWith(syncStatus: EntitySyncStatus.failed),
          );
        }
      }
    }

    return SyncRunResult(
      processedCount: processed,
      failedCount: failed,
      lastError: lastError,
    );
  }

  Future<void> pullRemoteSnapshot() async {
    final remoteCategories = await remote.fetchCategories();
    if (remoteCategories.isNotEmpty) {
      await store.upsertCategories(remoteCategories);
    }

    final remoteTransactions = await remote.fetchTransactions();
    for (final remoteTx in remoteTransactions) {
      final existing = await store.getTransactionById(remoteTx.id) ??
          await store.getTransactionByRemoteId(remoteTx.id);
      if (existing == null) {
        await store.upsertTransaction(remoteTx);
        continue;
      }

      // Last-Write-Wins: never overwrite unsynced local pending changes
      // unless the remote record is strictly newer. Preserve existing local ID
      // so locally-created synced records are updated in-place without duplicates.
      final shouldOverwrite = existing.syncStatus == EntitySyncStatus.synced ||
          remoteTx.updatedAt.isAfter(existing.updatedAt);
      if (shouldOverwrite) {
        await store.upsertTransaction(
          existing.copyWith(
            remoteId: remoteTx.id,
            categoryId: remoteTx.categoryId,
            transactionType: remoteTx.transactionType,
            amount: remoteTx.amount,
            transactionDate: remoteTx.transactionDate,
            merchant: remoteTx.merchant,
            description: remoteTx.description,
            isArchived: remoteTx.isArchived,
            syncStatus: EntitySyncStatus.synced,
            updatedAt: remoteTx.updatedAt,
          ),
        );
      }
    }
  }

  Future<SyncSummary> computeSummary({
    bool isSyncing = false,
    DateTime? lastSyncedAt,
    String? lastError,
  }) async {
    final all = await store.listAllQueue();
    final pendingCount = all
        .where(
          (e) =>
              e.status == SyncQueueStatus.pending ||
              e.status == SyncQueueStatus.processing,
        )
        .length;
    final failedCount =
        all.where((e) => e.status == SyncQueueStatus.failed).length;

    return SyncSummary(
      pendingCount: pendingCount,
      failedCount: failedCount,
      isSyncing: isSyncing,
      lastSyncedAt: lastSyncedAt,
      lastError: lastError,
    );
  }

  Future<void> _syncTransactionEntry(SyncQueueEntry entry) async {
    final payload = jsonDecode(entry.payloadJson) as Map<String, dynamic>;
    final localTx = await store.getTransactionById(entry.entityId);

    switch (entry.operation) {
      case SyncOperation.create:
        final created = await remote.createTransaction(payload);
        if (localTx != null) {
          await store.upsertTransaction(
            localTx.copyWith(
              remoteId: created.remoteId,
              syncStatus: EntitySyncStatus.synced,
              updatedAt: created.updatedAt,
            ),
          );
        }
      case SyncOperation.update:
        final targetId = localTx?.remoteId ?? entry.entityId;
        final updated = await remote.updateTransaction(targetId, payload);
        if (localTx != null) {
          await store.upsertTransaction(
            localTx.copyWith(
              syncStatus: EntitySyncStatus.synced,
              updatedAt: updated.updatedAt,
            ),
          );
        }
      case SyncOperation.delete:
        final targetId = localTx?.remoteId;
        if (targetId != null && targetId.isNotEmpty) {
          await remote.deleteTransaction(targetId);
        }
        if (localTx != null) {
          await store.upsertTransaction(
            localTx.copyWith(
              isArchived: true,
              syncStatus: EntitySyncStatus.synced,
              updatedAt: DateTime.now().toUtc(),
            ),
          );
        }
    }
  }
}
