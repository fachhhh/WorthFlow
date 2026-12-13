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
import 'package:worthflow/features/family/domain/family_models.dart';
import 'package:worthflow/features/family/domain/family_repository.dart';
import 'package:worthflow/features/family/presentation/family_controller.dart';
import 'package:worthflow/features/sync/data/sync_remote_client.dart';
import 'package:worthflow/features/sync/presentation/sync_controller.dart';
import 'package:worthflow/features/transactions/domain/transaction_models.dart';

class _FakeAuthRepository implements AuthRepository {
  bool initialToken = false;
  UserProfile? user;

  @override
  Future<bool> hasStoredToken() async => initialToken;

  @override
  Future<UserProfile> fetchCurrentUser() async {
    return user!;
  }

  @override
  Future<UserProfile> signInWithEmail({
    required String email,
    required String password,
  }) async {
    initialToken = true;
    user = UserProfile(
      id: 'user-1',
      authUserId: 'auth-1',
      email: email.trim(),
      status: 'active',
      createdAt: DateTime.utc(2026, 12, 13),
    );
    return user!;
  }

  @override
  Future<UserProfile> signInWithAccessToken(String accessToken) async {
    initialToken = true;
    return fetchCurrentUser();
  }

  @override
  Future<void> logout() async {
    initialToken = false;
    user = null;
  }
}

class _FakeFamilyRepository implements FamilyRepository {
  _FakeFamilyRepository(this._authRepo);

  final _FakeAuthRepository _authRepo;
  FamilyWorkspace? _family;
  final List<FamilyMember> _members = [];

  @override
  Future<FamilyWorkspace> createFamily({
    required String name,
    required String currencyCode,
    required String ownerDisplayName,
  }) async {
    final now = DateTime.utc(2026, 12, 13);
    _family = FamilyWorkspace(
      id: 'fam-1',
      name: name,
      currencyCode: currencyCode,
      createdAt: now,
      updatedAt: now,
    );
    final owner = FamilyMember(
      id: 'mem-1',
      familyId: 'fam-1',
      userId: 'user-1',
      displayName: ownerDisplayName,
      role: 'owner',
      isArchived: false,
      joinedAt: now,
    );
    _members
      ..clear()
      ..add(owner);

    final current = _authRepo.user!;
    _authRepo.user = UserProfile(
      id: current.id,
      authUserId: current.authUserId,
      email: current.email,
      status: current.status,
      createdAt: current.createdAt,
      activeMembership: ActiveMembership(
        id: owner.id,
        familyId: owner.familyId,
        displayName: owner.displayName,
        role: owner.role,
        joinedAt: owner.joinedAt,
      ),
    );
    return _family!;
  }

  @override
  Future<FamilyWorkspace> fetchFamily() async => _family!;

  @override
  Future<List<FamilyMember>> fetchMembers() async => List.of(_members);

  @override
  Future<FamilyMember> addMember({
    required String displayName,
    required String role,
    String? userId,
  }) async {
    final member = FamilyMember(
      id: 'mem-${_members.length + 1}',
      familyId: _family!.id,
      userId: userId,
      displayName: displayName,
      role: role,
      isArchived: false,
      joinedAt: DateTime.utc(2026, 12, 13),
    );
    _members.add(member);
    return member;
  }

  @override
  Future<void> archiveMember(String memberId) async {
    _members.removeWhere((m) => m.id == memberId);
  }
}

class _NoOpSyncRemoteClient implements SyncRemoteClient {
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
    'Unauthenticated user logs in, creates family workspace, lands on dashboard, and manages members',
    (WidgetTester tester) async {
      final fakeAuth = _FakeAuthRepository();
      final fakeFamily = _FakeFamilyRepository(fakeAuth);
      final store = InMemoryFinanceStore();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(fakeAuth),
            familyRepositoryProvider.overrideWithValue(fakeFamily),
            assetRepositoryProvider.overrideWithValue(_EmptyAssetRepo()),
            localFinanceStoreProvider.overrideWithValue(store),
            syncRemoteClientProvider.overrideWithValue(_NoOpSyncRemoteClient()),
          ],
          child: const WorthFlowApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Redirected to LoginPage
      expect(find.text('WorthFlow'), findsOneWidget);
      expect(find.byKey(const Key('login_submit_button')), findsOneWidget);

      // Sign in
      await tester.enterText(
        find.byKey(const Key('login_email_field')),
        'ayah@worthflow.test',
      );
      await tester.enterText(
        find.byKey(const Key('login_password_field')),
        'secret123',
      );
      await tester.tap(find.byKey(const Key('login_submit_button')));
      await tester.pumpAndSettle();

      // Redirected to CreateFamilyPage
      expect(find.text('Create Family Workspace'), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('family_name_field')),
        'Keluarga Fachri',
      );
      await tester.enterText(
        find.byKey(const Key('owner_display_name_field')),
        'Ayah',
      );
      await tester.tap(find.byKey(const Key('create_family_submit_button')));
      await tester.pumpAndSettle();

      // Redirected to Dashboard V1
      expect(find.text('WorthFlow Dashboard'), findsOneWidget);

      // Navigate to Family Workspace
      await tester.tap(find.byKey(const Key('open_family_button')));
      await tester.pumpAndSettle();

      expect(find.text('Keluarga Fachri'), findsWidgets);
      expect(find.text('Ayah'), findsOneWidget);
      expect(find.text('Family Members (1)'), findsOneWidget);

      // Add a child member via FAB dialog
      await tester.tap(find.byKey(const Key('add_member_fab')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('add_member_name_field')),
        'Adik',
      );
      await tester.tap(find.byKey(const Key('confirm_add_member_button')));
      await tester.pumpAndSettle();

      expect(find.text('Adik'), findsOneWidget);
      expect(find.text('Family Members (2)'), findsOneWidget);

      // Logout returns to LoginPage
      await tester.tap(find.byKey(const Key('logout_button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('login_submit_button')), findsOneWidget);
    },
  );
}
