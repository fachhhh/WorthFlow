import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/sync/domain/sync_models.dart';
import '../../features/transactions/domain/transaction_models.dart';
import 'app_database.dart';

abstract class LocalFinanceStore {
  Future<List<CategoryItem>> listCategories(String familyId);
  Future<void> upsertCategories(List<CategoryItem> categories);

  Future<List<TransactionItem>> listTransactions(String familyId);
  Future<TransactionItem?> getTransactionById(String id);
  Future<TransactionItem?> getTransactionByRemoteId(String remoteId);
  Future<void> upsertTransaction(TransactionItem tx);

  Future<void> enqueueSync(SyncQueueEntry entry);
  Future<List<SyncQueueEntry>> listActionableQueue({int maxRetries = 5});
  Future<List<SyncQueueEntry>> listAllQueue();
  Future<void> updateQueueEntry(SyncQueueEntry entry);
}

class DriftFinanceStore implements LocalFinanceStore {
  DriftFinanceStore(this._db);

  final AppDatabase _db;

  @override
  Future<List<CategoryItem>> listCategories(String familyId) async {
    final rows = await (_db.select(_db.localCategories)
          ..where((t) => t.familyId.equals(familyId) & t.isArchived.equals(false))
          ..orderBy([(t) => OrderingTerm.asc(t.name)]))
        .get();
    return rows
        .map(
          (row) => CategoryItem(
            id: row.id,
            familyId: row.familyId,
            name: row.name,
            type: row.type,
            icon: row.icon,
            color: row.color,
            isArchived: row.isArchived,
            updatedAt: row.updatedAt,
          ),
        )
        .toList();
  }

  @override
  Future<void> upsertCategories(List<CategoryItem> categories) async {
    await _db.batch((batch) {
      batch.insertAllOnConflictUpdate(
        _db.localCategories,
        categories
            .map(
              (c) => LocalCategoriesCompanion.insert(
                id: c.id,
                familyId: c.familyId,
                name: c.name,
                type: c.type,
                icon: Value(c.icon),
                color: Value(c.color),
                isArchived: Value(c.isArchived),
                updatedAt: c.updatedAt,
              ),
            )
            .toList(),
      );
    });
  }

  @override
  Future<List<TransactionItem>> listTransactions(String familyId) async {
    final rows = await (_db.select(_db.localTransactions)
          ..where(
            (t) => t.familyId.equals(familyId) & t.isArchived.equals(false),
          )
          ..orderBy([(t) => OrderingTerm.desc(t.transactionDate)]))
        .get();
    return rows.map(_mapTxRow).toList();
  }

  @override
  Future<TransactionItem?> getTransactionById(String id) async {
    final row = await (_db.select(_db.localTransactions)
          ..where((t) => t.id.equals(id)))
        .getSingleOrNull();
    return row == null ? null : _mapTxRow(row);
  }

  @override
  Future<TransactionItem?> getTransactionByRemoteId(String remoteId) async {
    final row = await (_db.select(_db.localTransactions)
          ..where((t) => t.remoteId.equals(remoteId)))
        .getSingleOrNull();
    return row == null ? null : _mapTxRow(row);
  }

  @override
  Future<void> upsertTransaction(TransactionItem tx) async {
    await _db.into(_db.localTransactions).insertOnConflictUpdate(
          LocalTransactionsCompanion.insert(
            id: tx.id,
            remoteId: Value(tx.remoteId),
            familyId: tx.familyId,
            memberId: tx.memberId,
            categoryId: tx.categoryId,
            transactionType: tx.transactionType,
            source: Value(tx.source),
            amount: tx.amount,
            transactionDate: tx.transactionDate,
            merchant: Value(tx.merchant),
            description: Value(tx.description),
            isArchived: Value(tx.isArchived),
            syncStatus: Value(tx.syncStatus.wireValue),
            createdAt: tx.createdAt,
            updatedAt: tx.updatedAt,
          ),
        );
  }

  @override
  Future<void> enqueueSync(SyncQueueEntry entry) async {
    await _db.into(_db.syncQueueItems).insertOnConflictUpdate(
          SyncQueueItemsCompanion.insert(
            queueId: entry.queueId,
            entityType: entry.entityType,
            entityId: entry.entityId,
            operation: entry.operation.wireValue,
            payloadJson: entry.payloadJson,
            status: Value(entry.status.wireValue),
            retryCount: Value(entry.retryCount),
            lastError: Value(entry.lastError),
            createdAt: entry.createdAt,
            updatedAt: entry.updatedAt,
          ),
        );
  }

  @override
  Future<List<SyncQueueEntry>> listActionableQueue({int maxRetries = 5}) async {
    final rows = await (_db.select(_db.syncQueueItems)
          ..where(
            (t) =>
                (t.status.equals('PENDING') | t.status.equals('FAILED')) &
                t.retryCount.isSmallerThanValue(maxRetries),
          )
          ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]))
        .get();
    return rows.map(_mapQueueRow).toList();
  }

  @override
  Future<List<SyncQueueEntry>> listAllQueue() async {
    final rows = await (_db.select(_db.syncQueueItems)
          ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]))
        .get();
    return rows.map(_mapQueueRow).toList();
  }

  @override
  Future<void> updateQueueEntry(SyncQueueEntry entry) => enqueueSync(entry);

  TransactionItem _mapTxRow(LocalTransaction row) {
    return TransactionItem(
      id: row.id,
      remoteId: row.remoteId,
      familyId: row.familyId,
      memberId: row.memberId,
      categoryId: row.categoryId,
      transactionType: row.transactionType,
      source: row.source,
      amount: row.amount,
      transactionDate: row.transactionDate,
      merchant: row.merchant,
      description: row.description,
      isArchived: row.isArchived,
      syncStatus: EntitySyncStatusCodec.fromWire(row.syncStatus),
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
    );
  }

  SyncQueueEntry _mapQueueRow(SyncQueueItem row) {
    return SyncQueueEntry(
      queueId: row.queueId,
      entityType: row.entityType,
      entityId: row.entityId,
      operation: SyncOperationCodec.fromWire(row.operation),
      payloadJson: row.payloadJson,
      status: SyncQueueStatusCodec.fromWire(row.status),
      retryCount: row.retryCount,
      lastError: row.lastError,
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
    );
  }
}

class InMemoryFinanceStore implements LocalFinanceStore {
  final Map<String, CategoryItem> _categories = {};
  final Map<String, TransactionItem> _transactions = {};
  final Map<String, SyncQueueEntry> _queue = {};

  @override
  Future<List<CategoryItem>> listCategories(String familyId) async {
    final items = _categories.values
        .where((c) => c.familyId == familyId && !c.isArchived)
        .toList()
      ..sort((a, b) => a.name.compareTo(b.name));
    return items;
  }

  @override
  Future<void> upsertCategories(List<CategoryItem> categories) async {
    for (final c in categories) {
      _categories[c.id] = c;
    }
  }

  @override
  Future<List<TransactionItem>> listTransactions(String familyId) async {
    final items = _transactions.values
        .where((t) => t.familyId == familyId && !t.isArchived)
        .toList()
      ..sort((a, b) => b.transactionDate.compareTo(a.transactionDate));
    return items;
  }

  @override
  Future<TransactionItem?> getTransactionById(String id) async {
    return _transactions[id];
  }

  @override
  Future<TransactionItem?> getTransactionByRemoteId(String remoteId) async {
    for (final tx in _transactions.values) {
      if (tx.remoteId == remoteId) {
        return tx;
      }
    }
    return null;
  }

  @override
  Future<void> upsertTransaction(TransactionItem tx) async {
    _transactions[tx.id] = tx;
  }

  @override
  Future<void> enqueueSync(SyncQueueEntry entry) async {
    _queue[entry.queueId] = entry;
  }

  @override
  Future<List<SyncQueueEntry>> listActionableQueue({int maxRetries = 5}) async {
    final items = _queue.values
        .where(
          (e) =>
              (e.status == SyncQueueStatus.pending ||
                  e.status == SyncQueueStatus.failed) &&
              e.retryCount < maxRetries,
        )
        .toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return items;
  }

  @override
  Future<List<SyncQueueEntry>> listAllQueue() async {
    final items = _queue.values.toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return items;
  }

  @override
  Future<void> updateQueueEntry(SyncQueueEntry entry) => enqueueSync(entry);
}

final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

final localFinanceStoreProvider = Provider<LocalFinanceStore>((ref) {
  if (kIsWeb) {
    return InMemoryFinanceStore();
  }
  return DriftFinanceStore(ref.watch(appDatabaseProvider));
});
