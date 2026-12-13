import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:worthflow/app.dart';
import 'package:worthflow/core/database/local_finance_store.dart';
import 'package:worthflow/features/admin/domain/admin_models.dart';
import 'package:worthflow/features/admin/domain/admin_repository.dart';
import 'package:worthflow/features/admin/presentation/admin_controller.dart';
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

class _FakeAdminRepository implements AdminRepository {
  @override
  Future<AdminOverview> fetchOverview() async {
    return AdminOverview(
      activeMembers: 3,
      activeTransactions: 12,
      activeAssets: 4,
      pendingDrafts: 1,
      connectedEmailAccounts: 1,
      recentAuditLogs: [
        AuditLogItem(
          id: 'log-1',
          entityType: 'transaction',
          entityId: 'tx-1',
          action: 'TRANSACTION_CREATED',
          createdAt: DateTime.utc(2026, 12, 13, 10, 0),
        ),
      ],
    );
  }

  @override
  Future<String> exportTransactionsCsv() async {
    return 'id,amount\ntx-1,50000\ntx-2,25000\n';
  }

  @override
  Future<List<int>> exportTransactionsXlsx() async => const [1, 2, 3, 4];

  @override
  Future<SheetsSyncResult> syncGoogleSheets(String spreadsheetId) async {
    return SheetsSyncResult(
      spreadsheetId: spreadsheetId,
      transactionsPushed: 12,
      assetsPushed: 4,
    );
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
    'Owner opens Admin Console, views monitoring stats & audit logs, exports CSV, and syncs Sheets',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(_OwnerAuthRepo()),
            assetRepositoryProvider.overrideWithValue(_EmptyAssetRepo()),
            adminRepositoryProvider.overrideWithValue(_FakeAdminRepository()),
            localFinanceStoreProvider.overrideWithValue(InMemoryFinanceStore()),
            syncRemoteClientProvider.overrideWithValue(_EmptyRemoteClient()),
          ],
          child: const WorthFlowApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Owner opens Admin Console from Dashboard AppBar
      await tester.tap(find.byKey(const Key('open_admin_button')));
      await tester.pumpAndSettle();

      expect(find.text('Admin & Export Console'), findsOneWidget);
      expect(find.text('Members: 3'), findsOneWidget);
      expect(find.text('Transactions: 12'), findsOneWidget);
      expect(find.text('TRANSACTION_CREATED'), findsOneWidget);

      // Export CSV
      final csvButton = find.byKey(const Key('export_csv_button'));
      await tester.ensureVisible(csvButton);
      await tester.tap(csvButton);
      await tester.pumpAndSettle();
      expect(find.text('CSV exported (2 rows).'), findsOneWidget);

      // Sync to Google Sheets
      final sheetsField = find.byKey(const Key('sheets_id_field'));
      await tester.ensureVisible(sheetsField);
      await tester.enterText(sheetsField, 'sheet-family-2026');
      final syncBtn = find.byKey(const Key('sync_sheets_button'));
      await tester.ensureVisible(syncBtn);
      await tester.pumpAndSettle();
      await tester.tap(syncBtn);
      await tester.pumpAndSettle();

      // Scroll back to top of ListView where status banner is rendered
      await tester.drag(find.byType(ListView), const Offset(0, 400));
      await tester.pumpAndSettle();

      expect(
        find.textContaining('Synced to Sheets: 12 transactions, 4 assets.'),
        findsOneWidget,
      );
    },
  );
}
