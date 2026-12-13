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
import 'package:worthflow/features/email/domain/email_models.dart';
import 'package:worthflow/features/email/domain/email_repository.dart';
import 'package:worthflow/features/email/presentation/email_controller.dart';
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

class _FakeEmailRepository implements EmailRepository {
  final List<EmailAccountItem> _accounts = [];
  final List<EmailMessageItem> _messages = [];

  @override
  Future<List<EmailAccountItem>> fetchAccounts() async => List.of(_accounts);

  @override
  Future<EmailAccountItem> addAccount({
    required String emailAddress,
    String provider = 'gmail',
  }) async {
    final acc = EmailAccountItem(
      id: 'acc-${_accounts.length + 1}',
      emailAddress: emailAddress.toLowerCase(),
      provider: provider,
      isActive: true,
    );
    _accounts.add(acc);
    return acc;
  }

  @override
  Future<void> deleteAccount(String accountId) async {
    _accounts.removeWhere((a) => a.id == accountId);
  }

  @override
  Future<EmailSyncResult> syncMessages({
    required String accountId,
    required List<Map<String, dynamic>> messages,
  }) async {
    for (final raw in messages) {
      _messages.add(
        EmailMessageItem(
          id: 'em-${_messages.length + 1}',
          emailAccountId: accountId,
          providerMessageId: raw['provider_message_id'] as String,
          sender: raw['sender'] as String,
          subject: raw['subject'] as String,
          receivedAt: DateTime.utc(2026, 12, 13),
          processingStatus: 'parsed',
        ),
      );
    }
    return EmailSyncResult(
      parsedCount: messages.length,
      ignoredCount: 0,
      skippedDuplicates: 0,
    );
  }

  @override
  Future<List<EmailMessageItem>> fetchMessages() async => List.of(_messages);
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
    'Owner connects Gmail account and syncs BCA bank notification email',
    (WidgetTester tester) async {
      final fakeEmail = _FakeEmailRepository();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(_OwnerAuthRepo()),
            assetRepositoryProvider.overrideWithValue(_EmptyAssetRepo()),
            emailRepositoryProvider.overrideWithValue(fakeEmail),
            localFinanceStoreProvider.overrideWithValue(InMemoryFinanceStore()),
            syncRemoteClientProvider.overrideWithValue(_EmptyRemoteClient()),
          ],
          child: const WorthFlowApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Open Email Ingestion page from Dashboard AppBar
      await tester.tap(find.byKey(const Key('open_email_button')));
      await tester.pumpAndSettle();

      expect(find.text('Email Bank Ingestion'), findsOneWidget);
      expect(find.text('Connected Accounts (0)'), findsOneWidget);

      // Connect Gmail
      await tester.enterText(
        find.byKey(const Key('connect_gmail_field')),
        'family.bca@gmail.com',
      );
      await tester.tap(find.byKey(const Key('connect_gmail_button')));
      await tester.pumpAndSettle();

      expect(find.text('Connected Accounts (1)'), findsOneWidget);
      expect(find.text('family.bca@gmail.com'), findsOneWidget);

      // Sync a BCA email notification
      final bodyField = find.byKey(const Key('email_body_field'));
      await tester.ensureVisible(bodyField);
      await tester.enterText(
        bodyField,
        'Merchant: Kopi Kenangan\nNominal: IDR 45.000,00',
      );
      final syncButton = find.byKey(const Key('sync_email_button'));
      await tester.ensureVisible(syncButton);
      await tester.pumpAndSettle();
      await tester.tap(syncButton);
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byKey(const Key('email_sync_summary')));
      expect(find.byKey(const Key('email_sync_summary')), findsOneWidget);
      expect(find.text('Processed Messages (1)'), findsOneWidget);
    },
  );
}
