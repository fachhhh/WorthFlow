import 'ocr_models.dart';

abstract class OcrRepository {
  Future<TransactionDraftItem> extractReceipt({
    required String imageUrl,
    String? rawText,
  });

  Future<List<TransactionDraftItem>> fetchDrafts({String? status});

  Future<TransactionDraftItem> approveDraft({
    required String draftId,
    required String categoryId,
    String? merchant,
    double? amount,
    String? description,
  });

  Future<TransactionDraftItem> rejectDraft(String draftId);
}
