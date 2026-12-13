import 'package:flutter_test/flutter_test.dart';
import 'package:worthflow/core/database/local_finance_store.dart';
import 'package:worthflow/core/network/api_exception.dart';
import 'package:worthflow/features/sync/data/sync_engine.dart';
import 'package:worthflow/features/sync/data/sync_remote_client.dart';
import 'package:worthflow/features/sync/domain/sync_models.dart';
import 'package:worthflow/features/transactions/data/offline_transaction_repository_impl.dart';
import 'package:worthflow/features/transactions/domain/transaction_models.dart';

class _FakeSyncRemoteClient implements SyncRemoteClient {
  bool isOffline = false;
  final List<CategoryItem> remoteCategories = [];
  final List<TransactionItem> remoteTransactions = [];
  int createCalls = 0;

  @override
  Future<List<CategoryItem>> fetchCategories() async {
    if (isOffline) {
      throw const ApiException(code: 'NETWORK_ERROR', message: 'Offline');
    }
    return List.of(remoteCategories);
  }

  @override
  Future<List<TransactionItem>> fetchTransactions() async {
    if (isOffline) {
      throw const ApiException(code: 'NETWORK_ERROR', message: 'Offline');
    }
    return List.of(remoteTransactions);
  }

  @override
  Future<TransactionItem> createTransaction(
    Map<String, dynamic> payload,
  ) async {
    if (isOffline) {
      throw const ApiException(code: 'NETWORK_ERROR', message: 'Offline');
    }
    createCalls++;
    final now = DateTime.now().toUtc();
    final created = TransactionItem(
      id: 'remote-tx-$createCalls',
      remoteId: 'remote-tx-$createCalls',
      familyId: 'fam-1',
      memberId: 'mem-1',
      categoryId: payload['category_id'] as String,
      transactionType: payload['transaction_type'] as String,
      source: 'manual',
      amount: double.parse(payload['amount'] as String),
      transactionDate: DateTime.parse(payload['transaction_date'] as String),
      merchant: payload['merchant'] as String?,
      description: payload['description'] as String?,
      isArchived: false,
      syncStatus: EntitySyncStatus.synced,
      createdAt: now,
      updatedAt: now,
    );
    remoteTransactions.add(created);
    return created;
  }

  @override
  Future<TransactionItem> updateTransaction(
    String remoteId,
    Map<String, dynamic> payload,
  ) async {
    if (isOffline) {
      throw const ApiException(code: 'NETWORK_ERROR', message: 'Offline');
    }
    final existing = remoteTransactions.firstWhere((t) => t.id == remoteId);
    return existing.copyWith(
      amount: double.parse(payload['amount'] as String),
      updatedAt: DateTime.now().toUtc(),
    );
  }

  @override
  Future<void> deleteTransaction(String remoteId) async {
    if (isOffline) {
      throw const ApiException(code: 'NETWORK_ERROR', message: 'Offline');
    }
    remoteTransactions.removeWhere((t) => t.id == remoteId);
  }
}

void main() {
  test('offline transaction queues, fails while offline, and retries to synced',
      () async {
    final store = InMemoryFinanceStore();
    final remote = _FakeSyncRemoteClient()..isOffline = true;
    final repo = OfflineTransactionRepositoryImpl(store);
    final engine = SyncEngine(store: store, remote: remote);

    // Create while offline -> succeeds locally
    final tx = await repo.createTransactionOffline(
      familyId: 'fam-1',
      memberId: 'mem-1',
      categoryId: 'cat-food',
      transactionType: 'expense',
      amount: 75000,
      transactionDate: DateTime.utc(2026, 12, 13),
      merchant: 'Sate Khas',
    );
    expect(tx.syncStatus, EntitySyncStatus.pending);

    // Sync attempt while offline -> fails safely with retryCount = 1
    final failedRun = await engine.processPendingQueue();
    expect(failedRun.processedCount, 0);
    expect(failedRun.failedCount, 1);

    final failedTx = await store.getTransactionById(tx.id);
    expect(failedTx?.syncStatus, EntitySyncStatus.failed);

    final queueAfterFail = await store.listAllQueue();
    expect(queueAfterFail.first.retryCount, 1);
    expect(queueAfterFail.first.status, SyncQueueStatus.failed);

    // Network comes back online -> retry succeeds
    remote.isOffline = false;
    final successRun = await engine.processPendingQueue();
    expect(successRun.processedCount, 1);
    expect(successRun.failedCount, 0);

    final syncedTx = await store.getTransactionById(tx.id);
    expect(syncedTx?.syncStatus, EntitySyncStatus.synced);
    expect(syncedTx?.remoteId, 'remote-tx-1');

    // Regression test for BUG-01: pulling remote snapshot after push must NOT
    // duplicate the locally-created transaction under a second row!
    await engine.pullRemoteSnapshot();
    final allLocal = await store.listTransactions('fam-1');
    expect(allLocal.length, 1);
    expect(allLocal.first.remoteId, 'remote-tx-1');
  });

  test('Last-Write-Wins preserves newer unsynced local edit during pull',
      () async {
    final store = InMemoryFinanceStore();
    final remote = _FakeSyncRemoteClient();
    final engine = SyncEngine(store: store, remote: remote);

    final older = DateTime.utc(2026, 12, 13, 8, 0);
    final newer = DateTime.utc(2026, 12, 13, 9, 0);

    await store.upsertTransaction(
      TransactionItem(
        id: 'tx-1',
        remoteId: 'tx-1',
        familyId: 'fam-1',
        memberId: 'mem-1',
        categoryId: 'cat-1',
        transactionType: 'expense',
        source: 'manual',
        amount: 99000,
        transactionDate: newer,
        isArchived: false,
        syncStatus: EntitySyncStatus.pending,
        createdAt: older,
        updatedAt: newer,
      ),
    );

    remote.remoteTransactions.add(
      TransactionItem(
        id: 'tx-1',
        remoteId: 'tx-1',
        familyId: 'fam-1',
        memberId: 'mem-1',
        categoryId: 'cat-1',
        transactionType: 'expense',
        source: 'manual',
        amount: 50000,
        transactionDate: older,
        isArchived: false,
        syncStatus: EntitySyncStatus.synced,
        createdAt: older,
        updatedAt: older,
      ),
    );

    await engine.pullRemoteSnapshot();

    final localAfterPull = await store.getTransactionById('tx-1');
    expect(localAfterPull?.amount, 99000);
    expect(localAfterPull?.syncStatus, EntitySyncStatus.pending);
  });
}
