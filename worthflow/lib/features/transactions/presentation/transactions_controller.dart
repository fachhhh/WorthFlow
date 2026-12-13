import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/local_finance_store.dart';
import '../../authentication/presentation/auth_controller.dart';
import '../../sync/presentation/sync_controller.dart';
import '../data/offline_transaction_repository_impl.dart';
import '../domain/transaction_models.dart';
import '../domain/transaction_repository.dart';

final offlineTransactionRepositoryProvider =
    Provider<OfflineTransactionRepository>((ref) {
  return OfflineTransactionRepositoryImpl(
    ref.watch(localFinanceStoreProvider),
  );
});

class TransactionsState {
  const TransactionsState({
    this.categories = const [],
    this.transactions = const [],
    this.isLoading = false,
    this.errorMessage,
  });

  final List<CategoryItem> categories;
  final List<TransactionItem> transactions;
  final bool isLoading;
  final String? errorMessage;

  DashboardSummary get summary =>
      DashboardSummary.fromTransactions(transactions);

  TransactionsState copyWith({
    List<CategoryItem>? categories,
    List<TransactionItem>? transactions,
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
  }) {
    return TransactionsState(
      categories: categories ?? this.categories,
      transactions: transactions ?? this.transactions,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class TransactionsController extends StateNotifier<TransactionsState> {
  TransactionsController(this._repository, this._ref)
      : super(const TransactionsState());

  final OfflineTransactionRepository _repository;
  final Ref _ref;

  Future<void> loadLocal({bool triggerSync = false}) async {
    final authState = _ref.read(authControllerProvider);
    final membership = authState.user?.activeMembership;
    if (membership == null) return;

    state = state.copyWith(isLoading: true, clearError: true);
    final categories = await _repository.listCategories(membership.familyId);
    final transactions = await _repository.listTransactions(membership.familyId);

    state = TransactionsState(
      categories: categories,
      transactions: transactions,
      isLoading: false,
    );

    await _ref.read(syncControllerProvider.notifier).refreshSummary();

    if (triggerSync &&
        _ref.read(authControllerProvider).user?.activeMembership != null) {
      await syncAndReload();
    }
  }

  Future<void> syncAndReload() async {
    if (_ref.read(authControllerProvider).user?.activeMembership == null) {
      return;
    }
    await _ref.read(syncControllerProvider.notifier).syncNow();
    await loadLocal(triggerSync: false);
  }

  Future<bool> addTransactionOffline({
    required String categoryId,
    required String transactionType,
    required double amount,
    required DateTime transactionDate,
    String? merchant,
    String? description,
    bool autoSync = true,
  }) async {
    final membership =
        _ref.read(authControllerProvider).user?.activeMembership;
    if (membership == null) return false;

    await _repository.createTransactionOffline(
      familyId: membership.familyId,
      memberId: membership.id,
      categoryId: categoryId,
      transactionType: transactionType,
      amount: amount,
      transactionDate: transactionDate,
      merchant: merchant,
      description: description,
    );

    await loadLocal(triggerSync: false);
    if (autoSync) {
      await _ref
          .read(syncControllerProvider.notifier)
          .syncNow(pullRemote: false);
      await loadLocal(triggerSync: false);
    }
    return true;
  }

  Future<void> deleteTransactionOffline(
    TransactionItem tx, {
    bool autoSync = true,
  }) async {
    await _repository.deleteTransactionOffline(tx);
    await loadLocal(triggerSync: false);
    if (autoSync) {
      await _ref
          .read(syncControllerProvider.notifier)
          .syncNow(pullRemote: false);
      await loadLocal(triggerSync: false);
    }
  }
}

final transactionsControllerProvider =
    StateNotifierProvider<TransactionsController, TransactionsState>((ref) {
  return TransactionsController(
    ref.watch(offlineTransactionRepositoryProvider),
    ref,
  );
});
