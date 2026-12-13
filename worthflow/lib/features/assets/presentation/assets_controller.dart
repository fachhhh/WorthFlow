import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../authentication/presentation/auth_controller.dart';
import '../data/asset_repository_impl.dart';
import '../domain/asset_models.dart';
import '../domain/asset_repository.dart';

final assetRepositoryProvider = Provider<AssetRepository>((ref) {
  return AssetRepositoryImpl(ref.watch(dioProvider));
});

class AssetsController extends StateNotifier<AssetsState> {
  AssetsController(this._repository, this._ref) : super(const AssetsState());

  final AssetRepository _repository;
  final Ref _ref;

  Future<void> loadAssets() async {
    if (_ref.read(authControllerProvider).user?.activeMembership == null) {
      return;
    }
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final assets = await _repository.fetchAssets();
      final summary = await _repository.fetchSummary();
      state = AssetsState(
        assets: assets,
        summary: summary,
        isLoading: false,
      );
    } on ApiException catch (err) {
      state = state.copyWith(isLoading: false, errorMessage: err.message);
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Failed to load assets.',
      );
    }
  }

  Future<bool> createAsset({
    required String name,
    required String assetType,
    required double initialBalance,
    String? institution,
  }) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final created = await _repository.createAsset(
        name: name,
        assetType: assetType,
        initialBalance: initialBalance,
        institution: institution,
      );
      final updatedList = [...state.assets, created];
      state = AssetsState(
        assets: updatedList,
        summary: AssetSummary.fromAssets(updatedList),
        isLoading: false,
      );
      return true;
    } on ApiException catch (err) {
      state = state.copyWith(isLoading: false, errorMessage: err.message);
      return false;
    }
  }

  Future<bool> updateValuation({
    required String assetId,
    required double valuationAmount,
    String? notes,
  }) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      await _repository.addValuation(
        assetId: assetId,
        valuationAmount: valuationAmount,
        valuationDate: DateTime.now().toUtc(),
        notes: notes,
      );
      final updatedList = state.assets
          .map(
            (a) => a.id == assetId
                ? a.copyWith(
                    currentBalance: valuationAmount,
                    updatedAt: DateTime.now().toUtc(),
                  )
                : a,
          )
          .toList();
      state = AssetsState(
        assets: updatedList,
        summary: AssetSummary.fromAssets(updatedList),
        isLoading: false,
      );
      return true;
    } on ApiException catch (err) {
      state = state.copyWith(isLoading: false, errorMessage: err.message);
      return false;
    }
  }

  Future<void> archiveAsset(String assetId) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      await _repository.archiveAsset(assetId);
      final updatedList = state.assets.where((a) => a.id != assetId).toList();
      state = AssetsState(
        assets: updatedList,
        summary: AssetSummary.fromAssets(updatedList),
        isLoading: false,
      );
    } on ApiException catch (err) {
      state = state.copyWith(isLoading: false, errorMessage: err.message);
    }
  }
}

final assetsControllerProvider =
    StateNotifierProvider<AssetsController, AssetsState>((ref) {
  return AssetsController(ref.watch(assetRepositoryProvider), ref);
});
