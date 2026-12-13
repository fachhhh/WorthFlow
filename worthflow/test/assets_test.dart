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

class _FakeAssetRepository implements AssetRepository {
  final List<AssetItem> _items = [
    AssetItem(
      id: 'asset-1',
      familyId: 'fam-1',
      name: 'BCA Tabungan',
      assetType: 'bank',
      institution: 'BCA',
      initialBalance: 100000000,
      currentBalance: 100000000,
      currencyCode: 'IDR',
      isArchived: false,
      updatedAt: DateTime.utc(2026, 12, 13),
    ),
    AssetItem(
      id: 'asset-2',
      familyId: 'fam-1',
      name: 'KPR Rumah',
      assetType: 'loan',
      institution: 'Mandiri',
      initialBalance: 30000000,
      currentBalance: 30000000,
      currencyCode: 'IDR',
      isArchived: false,
      updatedAt: DateTime.utc(2026, 12, 13),
    ),
  ];

  @override
  Future<List<AssetItem>> fetchAssets() async => List.of(_items);

  @override
  Future<AssetSummary> fetchSummary() async => AssetSummary.fromAssets(_items);

  @override
  Future<AssetItem> createAsset({
    required String name,
    required String assetType,
    required double initialBalance,
    String? institution,
    String currencyCode = 'IDR',
  }) async {
    final created = AssetItem(
      id: 'asset-${_items.length + 1}',
      familyId: 'fam-1',
      name: name,
      assetType: assetType,
      institution: institution?.isEmpty == true ? null : institution,
      initialBalance: initialBalance,
      currentBalance: initialBalance,
      currencyCode: currencyCode,
      isArchived: false,
      updatedAt: DateTime.utc(2026, 12, 13),
    );
    _items.add(created);
    return created;
  }

  @override
  Future<AssetValuationItem> addValuation({
    required String assetId,
    required double valuationAmount,
    required DateTime valuationDate,
    String? notes,
  }) async {
    return AssetValuationItem(
      id: 'val-1',
      assetId: assetId,
      valuationAmount: valuationAmount,
      valuationDate: valuationDate,
      notes: notes,
    );
  }

  @override
  Future<void> archiveAsset(String assetId) async {
    _items.removeWhere((a) => a.id == assetId);
  }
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
  test('AssetSummary calculates netWorth = totalAssets - totalLiabilities', () {
    final now = DateTime.utc(2026, 12, 13);
    final summary = AssetSummary.fromAssets([
      AssetItem(
        id: '1',
        familyId: 'f1',
        name: 'Cash',
        assetType: 'cash',
        initialBalance: 10000000,
        currentBalance: 10000000,
        currencyCode: 'IDR',
        isArchived: false,
        updatedAt: now,
      ),
      AssetItem(
        id: '2',
        familyId: 'f1',
        name: 'Loan',
        assetType: 'loan',
        initialBalance: 4000000,
        currentBalance: 4000000,
        currencyCode: 'IDR',
        isArchived: false,
        updatedAt: now,
      ),
    ]);

    expect(summary.totalAssets, 10000000);
    expect(summary.totalLiabilities, 4000000);
    expect(summary.netWorth, 6000000);
    expect(summary.assetCount, 2);
  });

  testWidgets('Dashboard V2 shows Net Worth and navigates to AssetsPage to add asset',
      (WidgetTester tester) async {
    final fakeAssets = _FakeAssetRepository();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(_OwnerAuthRepo()),
          assetRepositoryProvider.overrideWithValue(fakeAssets),
          localFinanceStoreProvider.overrideWithValue(InMemoryFinanceStore()),
          syncRemoteClientProvider.overrideWithValue(_EmptyRemoteClient()),
        ],
        child: const WorthFlowApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Dashboard V2 shows Net Worth (100M - 30M = 70M)
    expect(find.byKey(const Key('net_worth_card')), findsOneWidget);
    expect(find.text('2 accounts ›'), findsOneWidget);

    // Navigate to AssetsPage
    await tester.tap(find.byKey(const Key('net_worth_card')));
    await tester.pumpAndSettle();

    expect(find.text('Family Assets & Net Worth'), findsOneWidget);
    expect(find.text('BCA Tabungan'), findsOneWidget);
    expect(find.text('KPR Rumah'), findsOneWidget);

    // Add a new asset via FAB dialog
    await tester.tap(find.byKey(const Key('add_asset_fab')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('asset_name_field')),
      'Emas Antam',
    );
    await tester.enterText(
      find.byKey(const Key('asset_balance_field')),
      '15000000',
    );
    await tester.tap(find.byKey(const Key('confirm_add_asset_button')));
    await tester.pumpAndSettle();

    expect(find.text('Emas Antam'), findsOneWidget);
    expect(find.text('Tracked Accounts & Assets (3)'), findsOneWidget);
  });
}
