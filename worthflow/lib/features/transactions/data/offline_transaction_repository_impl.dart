import 'dart:convert';

import 'package:uuid/uuid.dart';

import '../../../core/database/local_finance_store.dart';
import '../../sync/domain/sync_models.dart';
import '../domain/transaction_models.dart';
import '../domain/transaction_repository.dart';

class OfflineTransactionRepositoryImpl implements OfflineTransactionRepository {
  OfflineTransactionRepositoryImpl(this._store, {Uuid? uuid})
      : _uuid = uuid ?? const Uuid();

  final LocalFinanceStore _store;
  final Uuid _uuid;

  @override
  Future<List<CategoryItem>> listCategories(String familyId) {
    return _store.listCategories(familyId);
  }

  @override
  Future<List<TransactionItem>> listTransactions(String familyId) {
    return _store.listTransactions(familyId);
  }

  @override
  Future<TransactionItem> createTransactionOffline({
    required String familyId,
    required String memberId,
    required String categoryId,
    required String transactionType,
    required double amount,
    required DateTime transactionDate,
    String? merchant,
    String? description,
  }) async {
    final now = DateTime.now().toUtc();
    final localId = _uuid.v4();
    final cleanMerchant = merchant?.trim();
    final cleanDescription = description?.trim();

    final tx = TransactionItem(
      id: localId,
      familyId: familyId,
      memberId: memberId,
      categoryId: categoryId,
      transactionType: transactionType,
      source: 'manual',
      amount: amount,
      transactionDate: transactionDate.toUtc(),
      merchant: (cleanMerchant == null || cleanMerchant.isEmpty)
          ? null
          : cleanMerchant,
      description: (cleanDescription == null || cleanDescription.isEmpty)
          ? null
          : cleanDescription,
      isArchived: false,
      syncStatus: EntitySyncStatus.pending,
      createdAt: now,
      updatedAt: now,
    );

    await _store.upsertTransaction(tx);

    final payload = {
      'category_id': categoryId,
      'transaction_type': transactionType,
      'source': 'manual',
      'amount': amount.toStringAsFixed(2),
      'transaction_date': tx.transactionDate.toIso8601String(),
      if (tx.merchant != null) 'merchant': tx.merchant,
      if (tx.description != null) 'description': tx.description,
    };

    await _store.enqueueSync(
      SyncQueueEntry(
        queueId: _uuid.v4(),
        entityType: 'TRANSACTION',
        entityId: localId,
        operation: SyncOperation.create,
        payloadJson: jsonEncode(payload),
        status: SyncQueueStatus.pending,
        retryCount: 0,
        createdAt: now,
        updatedAt: now,
      ),
    );

    return tx;
  }

  @override
  Future<TransactionItem> updateTransactionOffline({
    required TransactionItem existing,
    required double amount,
    String? merchant,
    String? description,
  }) async {
    final now = DateTime.now().toUtc();
    final updated = existing.copyWith(
      amount: amount,
      merchant: merchant?.trim(),
      description: description?.trim(),
      syncStatus: EntitySyncStatus.pending,
      updatedAt: now,
    );

    await _store.upsertTransaction(updated);

    final payload = {
      'amount': amount.toStringAsFixed(2),
      if (updated.merchant != null) 'merchant': updated.merchant,
      if (updated.description != null) 'description': updated.description,
    };

    await _store.enqueueSync(
      SyncQueueEntry(
        queueId: _uuid.v4(),
        entityType: 'TRANSACTION',
        entityId: existing.id,
        operation: SyncOperation.update,
        payloadJson: jsonEncode(payload),
        status: SyncQueueStatus.pending,
        retryCount: 0,
        createdAt: now,
        updatedAt: now,
      ),
    );

    return updated;
  }

  @override
  Future<void> deleteTransactionOffline(TransactionItem existing) async {
    final now = DateTime.now().toUtc();
    final archived = existing.copyWith(
      isArchived: true,
      syncStatus: EntitySyncStatus.pending,
      updatedAt: now,
    );

    await _store.upsertTransaction(archived);

    await _store.enqueueSync(
      SyncQueueEntry(
        queueId: _uuid.v4(),
        entityType: 'TRANSACTION',
        entityId: existing.id,
        operation: SyncOperation.delete,
        payloadJson: jsonEncode({'id': existing.remoteId ?? existing.id}),
        status: SyncQueueStatus.pending,
        retryCount: 0,
        createdAt: now,
        updatedAt: now,
      ),
    );
  }
}
