import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../data/ocr_repository_impl.dart';
import '../domain/ocr_models.dart';
import '../domain/ocr_repository.dart';

final ocrRepositoryProvider = Provider<OcrRepository>((ref) {
  return OcrRepositoryImpl(ref.watch(dioProvider));
});

class OcrController extends StateNotifier<OcrDraftsState> {
  OcrController(this._repository) : super(const OcrDraftsState());

  final OcrRepository _repository;

  Future<void> loadDrafts() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final drafts = await _repository.fetchDrafts();
      state = OcrDraftsState(drafts: drafts, isLoading: false);
    } on ApiException catch (err) {
      state = state.copyWith(isLoading: false, errorMessage: err.message);
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Failed to load transaction drafts.',
      );
    }
  }

  Future<TransactionDraftItem?> extractReceipt({
    required String imageUrl,
    String? rawText,
  }) async {
    state = state.copyWith(isExtracting: true, clearError: true);
    try {
      final draft = await _repository.extractReceipt(
        imageUrl: imageUrl,
        rawText: rawText,
      );
      state = state.copyWith(
        drafts: [draft, ...state.drafts],
        isExtracting: false,
      );
      return draft;
    } on ApiException catch (err) {
      state = state.copyWith(isExtracting: false, errorMessage: err.message);
      return null;
    }
  }

  Future<bool> approveDraft({
    required String draftId,
    required String categoryId,
    String? merchant,
    double? amount,
    String? description,
  }) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final updated = await _repository.approveDraft(
        draftId: draftId,
        categoryId: categoryId,
        merchant: merchant,
        amount: amount,
        description: description,
      );
      state = state.copyWith(
        drafts: state.drafts
            .map((d) => d.id == draftId ? updated : d)
            .toList(),
        isLoading: false,
      );
      return true;
    } on ApiException catch (err) {
      state = state.copyWith(isLoading: false, errorMessage: err.message);
      return false;
    }
  }

  Future<void> rejectDraft(String draftId) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final updated = await _repository.rejectDraft(draftId);
      state = state.copyWith(
        drafts: state.drafts
            .map((d) => d.id == draftId ? updated : d)
            .toList(),
        isLoading: false,
      );
    } on ApiException catch (err) {
      state = state.copyWith(isLoading: false, errorMessage: err.message);
    }
  }
}

final ocrControllerProvider =
    StateNotifierProvider<OcrController, OcrDraftsState>((ref) {
  return OcrController(ref.watch(ocrRepositoryProvider));
});
