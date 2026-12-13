import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../authentication/presentation/auth_controller.dart';
import '../data/family_repository_impl.dart';
import '../domain/family_models.dart';
import '../domain/family_repository.dart';

final familyRepositoryProvider = Provider<FamilyRepository>((ref) {
  return FamilyRepositoryImpl(ref.watch(dioProvider));
});

class FamilyController extends StateNotifier<FamilyWorkspaceState> {
  FamilyController(this._repository, this._ref)
      : super(const FamilyWorkspaceState());

  final FamilyRepository _repository;
  final Ref _ref;

  Future<void> loadWorkspace() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final family = await _repository.fetchFamily();
      final members = await _repository.fetchMembers();
      state = FamilyWorkspaceState(
        family: family,
        members: members,
        isLoading: false,
      );
    } on ApiException catch (err) {
      state = state.copyWith(isLoading: false, errorMessage: err.message);
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Failed to load family workspace.',
      );
    }
  }

  Future<bool> createFamily({
    required String name,
    required String currencyCode,
    required String ownerDisplayName,
  }) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final family = await _repository.createFamily(
        name: name,
        currencyCode: currencyCode,
        ownerDisplayName: ownerDisplayName,
      );
      await _ref.read(authControllerProvider.notifier).refreshProfile();
      final members = await _repository.fetchMembers();
      state = FamilyWorkspaceState(
        family: family,
        members: members,
        isLoading: false,
      );
      return true;
    } on ApiException catch (err) {
      state = state.copyWith(isLoading: false, errorMessage: err.message);
      return false;
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Failed to create family workspace.',
      );
      return false;
    }
  }

  Future<bool> addMember({
    required String displayName,
    required String role,
  }) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final created = await _repository.addMember(
        displayName: displayName,
        role: role,
      );
      state = state.copyWith(
        members: [...state.members, created],
        isLoading: false,
      );
      return true;
    } on ApiException catch (err) {
      state = state.copyWith(isLoading: false, errorMessage: err.message);
      return false;
    }
  }

  Future<void> archiveMember(String memberId) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      await _repository.archiveMember(memberId);
      state = state.copyWith(
        members: state.members.where((m) => m.id != memberId).toList(),
        isLoading: false,
      );
    } on ApiException catch (err) {
      state = state.copyWith(isLoading: false, errorMessage: err.message);
    }
  }
}

final familyControllerProvider =
    StateNotifierProvider<FamilyController, FamilyWorkspaceState>((ref) {
  return FamilyController(ref.watch(familyRepositoryProvider), ref);
});
