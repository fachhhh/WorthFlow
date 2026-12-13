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
import 'package:worthflow/features/ocr/domain/ocr_models.dart';
import 'package:worthflow/features/ocr/domain/ocr_repository.dart';
import 'package:worthflow/features/ocr/presentation/ocr_controller.dart';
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

class _FakeOcrRepository implements OcrRepository {
  final List<TransactionDraftItem> _drafts = [];

  @override
  Future<TransactionDraftItem> extractReceipt({
    required String imageUrl,
    String? rawText,
  }) async {
    final draft = TransactionDraftItem(
      id: 'draft-${_drafts.length + 1}',
      sourceType: 'ocr',
      merchant: 'INDOMARET SUDIRMAN',
      amount: 37500,
      transactionDate: DateTime.utc(2026, 12, 13),
      description: 'Receipt OCR',
      status: 'pending_review',
    );
    _drafts.insert(0, draft);
    return draft;
  }

  @override
  Future<List<TransactionDraftItem>> fetchDrafts({String? status}) async {
    return List.of(_drafts);
  }

  @override
  Future<TransactionDraftItem> approveDraft({
    required String draftId,
    required String categoryId,
    String? merchant,
    double? amount,
    String? description,
  }) async {
    final idx = _drafts.indexWhere((d) => d.id == draftId);
    final old = _drafts[idx];
    final updated = TransactionDraftItem(
      id: old.id,
      sourceType: old.sourceType,
      merchant: merchant ?? old.merchant,
      amount: amount ?? old.amount,
      transactionDate: old.transactionDate,
      suggestedCategoryId: categoryId,
      description: description ?? old.description,
      status: 'approved',
    );
    _drafts[idx] = updated;
    return updated;
  }

  @override
  Future<TransactionDraftItem> rejectDraft(String draftId) async {
    final idx = _drafts.indexWhere((d) => d.id == draftId);
    final old = _drafts[idx];
    final updated = TransactionDraftItem(
      id: old.id,
      sourceType: old.sourceType,
      merchant: old.merchant,
      amount: old.amount,
      transactionDate: old.transactionDate,
      status: 'rejected',
    );
    _drafts[idx] = updated;
    return updated;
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
    'User opens Receipt OCR from Dashboard, extracts receipt to draft, and approves it',
    (WidgetTester tester) async {
      final fakeOcr = _FakeOcrRepository();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(_OwnerAuthRepo()),
            assetRepositoryProvider.overrideWithValue(_EmptyAssetRepo()),
            ocrRepositoryProvider.overrideWithValue(fakeOcr),
            localFinanceStoreProvider.overrideWithValue(InMemoryFinanceStore()),
            syncRemoteClientProvider.overrideWithValue(_EmptyRemoteClient()),
          ],
          child: const WorthFlowApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Open Receipt OCR page from Dashboard AppBar
      await tester.tap(find.byKey(const Key('open_ocr_button')));
      await tester.pumpAndSettle();

      expect(find.text('Receipt OCR & Drafts'), findsOneWidget);
      expect(find.text('Pending Review Drafts (0)'), findsOneWidget);

      // Extract receipt
      await tester.enterText(
        find.byKey(const Key('ocr_raw_text_field')),
        'INDOMARET SUDIRMAN\nTOTAL Rp 37.500',
      );
      await tester.tap(find.byKey(const Key('extract_receipt_button')));
      await tester.pumpAndSettle();

      expect(find.text('Pending Review Drafts (1)'), findsOneWidget);
      expect(find.text('INDOMARET SUDIRMAN'), findsOneWidget);

      // Review & Approve draft
      await tester.tap(find.byKey(const Key('review_draft_draft-1')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('review_amount_field')),
        '38000',
      );
      await tester.tap(find.byKey(const Key('confirm_approve_draft_button')));
      await tester.pumpAndSettle();

      expect(find.text('Pending Review Drafts (0)'), findsOneWidget);
    },
  );
}
