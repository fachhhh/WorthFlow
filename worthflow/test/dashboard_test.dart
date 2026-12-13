import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:worthflow/app.dart';
import 'package:worthflow/core/database/local_finance_store.dart';
import 'package:worthflow/core/network/api_exception.dart';
import 'package:worthflow/features/assets/domain/asset_models.dart';
import 'package:worthflow/features/assets/domain/asset_repository.dart';
import 'package:worthflow/features/assets/presentation/assets_controller.dart';
import 'package:worthflow/features/authentication/domain/auth_models.dart';
import 'package:worthflow/features/authentication/domain/auth_repository.dart';
import 'package:worthflow/features/authentication/presentation/auth_controller.dart';
import 'package:worthflow/features/sync/data/sync_remote_client.dart';
import 'package:worthflow/features/sync/domain/sync_models.dart';
import 'package:worthflow/features/sync/presentation/sync_controller.dart';
import 'package:worthflow/features/transactions/domain/transaction_models.dart';

class _SignedInAuthRepo implements AuthRepository {
  final _user = UserProfile(
    id: 'user-1',
    authUserId: 'auth-1',
    email: 'ayah@worthflow.test',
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

class _ToggleableRemoteClient implements SyncRemoteClient {
  bool isOffline = true;
  int _counter = 0;

  @override
  Future<List<CategoryItem>> fetchCategories() async {
    if (isOffline) {
      throw const ApiException(code: 'NETWORK_ERROR', message: 'Offline');
    }
    return const [];
  }

  @override
  Future<List<TransactionItem>> fetchTransactions() async {
    if (isOffline) {
      throw const ApiException(code: 'NETWORK_ERROR', message: 'Offline');
    }
    return const [];
  }

  @override
  Future<TransactionItem> createTransaction(
    Map<String, dynamic> payload,
  ) async {
    if (isOffline) {
      throw const ApiException(code: 'NETWORK_ERROR', message: 'Offline');
    }
    _counter++;
    final now = DateTime.now().toUtc();
    return TransactionItem(
      id: 'remote-$_counter',
      remoteId: 'remote-$_counter',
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
  }

  @override
  Future<TransactionItem> updateTransaction(
    String remoteId,
    Map<String, dynamic> payload,
  ) async {
    throw UnimplementedError();
  }

  @override
  Future<void> deleteTransaction(String remoteId) async {}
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

void main() {
  testWidgets(
    'Dashboard V1 records offline transaction and syncs when connection returns',
    (WidgetTester tester) async {
      final store = InMemoryFinanceStore();
      final remote = _ToggleableRemoteClient()..isOffline = true;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(_SignedInAuthRepo()),
            assetRepositoryProvider.overrideWithValue(_EmptyAssetRepo()),
            localFinanceStoreProvider.overrideWithValue(store),
            syncRemoteClientProvider.overrideWithValue(remote),
          ],
          child: const WorthFlowApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Lands on Dashboard V1
      expect(find.text('WorthFlow Dashboard'), findsOneWidget);
      expect(find.text('Recent Transactions (0)'), findsOneWidget);

      // Add transaction while offline -> never blocks user input
      await tester.tap(find.byKey(const Key('add_transaction_fab')));
      await tester.pumpAndSettle();

      await tester.enterText(find.byKey(const Key('tx_amount_field')), '50000');
      await tester.enterText(
        find.byKey(const Key('tx_merchant_field')),
        'Warung Padang',
      );
      await tester.tap(find.byKey(const Key('save_tx_button')));
      await tester.pumpAndSettle();

      // Back on Dashboard V1 showing transaction and Failed (1) sync badge
      expect(find.text('Warung Padang'), findsOneWidget);
      expect(find.text('Recent Transactions (1)'), findsOneWidget);
      expect(find.text('Sync Status: Failed (1)'), findsOneWidget);

      // Network recovers -> tap sync banner -> status turns Synced
      remote.isOffline = false;
      await tester.tap(find.byKey(const Key('sync_status_banner')));
      await tester.pumpAndSettle();

      expect(find.text('Sync Status: Synced'), findsOneWidget);
    },
  );
}
