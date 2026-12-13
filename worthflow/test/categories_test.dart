import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:worthflow/app.dart';
import 'package:worthflow/core/database/local_finance_store.dart';
import 'package:worthflow/features/assets/domain/asset_models.dart';
import 'package:worthflow/features/assets/domain/asset_repository.dart';
import 'package:worthflow/features/assets/presentation/assets_controller.dart';
import 'package:worthflow/features/authentication/domain/auth_models.dart';
import 'package:worthflow/features/authentication/domain/auth_repository.dart';
import 'package:worthflow/features/authentication/presentation/auth_controller.dart';
import 'package:worthflow/features/categories/domain/category_repository.dart';
import 'package:worthflow/features/categories/presentation/categories_controller.dart';
import 'package:worthflow/features/sync/data/sync_remote_client.dart';
import 'package:worthflow/features/sync/presentation/sync_controller.dart';
import 'package:worthflow/features/transactions/domain/transaction_models.dart';

class _OwnerAuthRepo implements AuthRepository {
  final _user = UserProfile(
    id: 'user-1',
    authUserId: 'auth-1',
    email: 'owner@worthflow.test',
    status: 'active',
    createdAt: DateTime.utc(2026, 12, 13),
    activeMembership: ActiveMembership(
      id: 'mem-1',
      familyId: 'fam-1',
      displayName: 'Ayah',
      role: 'owner',
      joinedAt: DateTime.utc(2026, 12, 13),
    ),
  );

  @override
  Future<bool> hasStoredToken() async => true;

  @override
  Future<UserProfile> fetchCurrentUser() async => _user;

  @override
  Future<UserProfile> signInWithEmail({
    required String email,
    required String password,
  }) async =>
      _user;

  @override
  Future<UserProfile> signInWithAccessToken(String accessToken) async => _user;

  @override
  Future<void> logout() async {}
}

class _FakeCategoryRepository implements CategoryRepository {
  final List<CategoryItem> _items = [];

  @override
  Future<List<CategoryItem>> fetchCategories() async => List.of(_items);

  @override
  Future<CategoryItem> createCategory({
    required String name,
    required String type,
  }) async {
    final created = CategoryItem(
      id: 'cat-${_items.length + 1}',
      familyId: 'fam-1',
      name: name,
      type: type,
      isArchived: false,
      updatedAt: DateTime.utc(2026, 12, 13),
    );
    _items.add(created);
    return created;
  }

  @override
  Future<void> archiveCategory(String categoryId) async {
    _items.removeWhere((c) => c.id == categoryId);
  }
}

class _EmptyAssetRepo implements AssetRepository {
  @override
  Future<List<AssetItem>> fetchAssets() async => const [];

  @override
  Future<AssetSummary> fetchSummary() async => const AssetSummary();

  @override
  Future<AssetItem> createAsset({
    required String name,
    required String assetType,
    required double initialBalance,
    String? institution,
    String currencyCode = 'IDR',
  }) {
    throw UnimplementedError();
  }

  @override
  Future<AssetValuationItem> addValuation({
    required String assetId,
    required double valuationAmount,
    required DateTime valuationDate,
    String? notes,
  }) {
    throw UnimplementedError();
  }

  @override
  Future<void> archiveAsset(String assetId) async {}
}

class _EmptyRemoteClient implements SyncRemoteClient {
  @override
  Future<List<CategoryItem>> fetchCategories() async => const [];

  @override
  Future<List<TransactionItem>> fetchTransactions() async => const [];

  @override
  Future<TransactionItem> createTransaction(Map<String, dynamic> payload) {
    throw UnimplementedError();
  }

  @override
  Future<TransactionItem> updateTransaction(
    String remoteId,
    Map<String, dynamic> payload,
  ) {
    throw UnimplementedError();
  }

  @override
  Future<void> deleteTransaction(String remoteId) async {}
}

void main() {
  testWidgets(
    'Owner opens Categories from Dashboard and creates a new category',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(_OwnerAuthRepo()),
            assetRepositoryProvider.overrideWithValue(_EmptyAssetRepo()),
            categoryRepositoryProvider.overrideWithValue(
              _FakeCategoryRepository(),
            ),
            localFinanceStoreProvider.overrideWithValue(InMemoryFinanceStore()),
            syncRemoteClientProvider.overrideWithValue(_EmptyRemoteClient()),
          ],
          child: const WorthFlowApp(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('open_categories_button')));
      await tester.pumpAndSettle();

      expect(find.text('Active Categories (0)'), findsOneWidget);

      await tester.tap(find.byKey(const Key('add_category_fab')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('category_name_field')),
        'Groceries',
      );
      await tester.tap(find.byKey(const Key('confirm_add_category_button')));
      await tester.pumpAndSettle();

      expect(find.text('Groceries'), findsOneWidget);
      expect(find.text('Active Categories (1)'), findsOneWidget);
    },
  );
}
