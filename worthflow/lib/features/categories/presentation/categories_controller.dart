import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/local_finance_store.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../transactions/domain/transaction_models.dart';
import '../../transactions/presentation/transactions_controller.dart';
import '../data/category_repository_impl.dart';
import '../domain/category_repository.dart';

final categoryRepositoryProvider = Provider<CategoryRepository>((ref) {
  return CategoryRepositoryImpl(ref.watch(dioProvider));
});

class CategoriesState {
  const CategoriesState({
    this.categories = const [],
    this.isLoading = false,
    this.errorMessage,
  });

  final List<CategoryItem> categories;
  final bool isLoading;
  final String? errorMessage;

  CategoriesState copyWith({
    List<CategoryItem>? categories,
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
  }) {
    return CategoriesState(
      categories: categories ?? this.categories,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class CategoriesController extends StateNotifier<CategoriesState> {
  CategoriesController(this._repository, this._ref)
      : super(const CategoriesState());

  final CategoryRepository _repository;
  final Ref _ref;

  Future<void> loadCategories() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final items = await _repository.fetchCategories();
      await _ref.read(localFinanceStoreProvider).upsertCategories(items);
      await _ref.read(transactionsControllerProvider.notifier).loadLocal();
      state = CategoriesState(categories: items, isLoading: false);
    } on ApiException catch (err) {
      state = state.copyWith(isLoading: false, errorMessage: err.message);
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Failed to load categories.',
      );
    }
  }

  Future<bool> createCategory({
    required String name,
    required String type,
  }) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final created = await _repository.createCategory(name: name, type: type);
      final updated = [...state.categories, created]
        ..sort((a, b) => a.name.compareTo(b.name));
      await _ref.read(localFinanceStoreProvider).upsertCategories([created]);
      await _ref.read(transactionsControllerProvider.notifier).loadLocal();
      state = CategoriesState(categories: updated, isLoading: false);
      return true;
    } on ApiException catch (err) {
      state = state.copyWith(isLoading: false, errorMessage: err.message);
      return false;
    }
  }

  Future<void> archiveCategory(String categoryId) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      await _repository.archiveCategory(categoryId);
      final remaining =
          state.categories.where((c) => c.id != categoryId).toList();
      state = CategoriesState(categories: remaining, isLoading: false);
    } on ApiException catch (err) {
      state = state.copyWith(isLoading: false, errorMessage: err.message);
    }
  }
}

final categoriesControllerProvider =
    StateNotifierProvider<CategoriesController, CategoriesState>((ref) {
  return CategoriesController(ref.watch(categoryRepositoryProvider), ref);
});
