import 'transaction_models.dart';

abstract class OfflineTransactionRepository {
  Future<List<CategoryItem>> listCategories(String familyId);

  Future<List<TransactionItem>> listTransactions(String familyId);

  Future<TransactionItem> createTransactionOffline({
    required String familyId,
    required String memberId,
    required String categoryId,
    required String transactionType,
    required double amount,
    required DateTime transactionDate,
    String? merchant,
    String? description,
  });

  Future<TransactionItem> updateTransactionOffline({
    required TransactionItem existing,
    required double amount,
    String? merchant,
    String? description,
  });

  Future<void> deleteTransactionOffline(TransactionItem existing);
}
