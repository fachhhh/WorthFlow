import 'package:dio/dio.dart';

import '../../../core/network/api_client.dart';
import '../domain/ocr_models.dart';
import '../domain/ocr_repository.dart';

class OcrRepositoryImpl implements OcrRepository {
  OcrRepositoryImpl(this._dio);

  final Dio _dio;

  @override
  Future<TransactionDraftItem> extractReceipt({
    required String imageUrl,
    String? rawText,
  }) async {
    try {
      final response = await _dio.post<dynamic>(
        '/receipts/extract',
        data: {
          'image_url': imageUrl.trim(),
          if (rawText != null && rawText.trim().isNotEmpty)
            'raw_text': rawText.trim(),
        },
      );
      final data = unwrapApiResponse(response) as Map<String, dynamic>;
      return TransactionDraftItem.fromJson(
        data['draft'] as Map<String, dynamic>,
      );
    } on DioException catch (err) {
      throw mapDioException(err);
    }
  }

  @override
  Future<List<TransactionDraftItem>> fetchDrafts({String? status}) async {
    try {
      final response = await _dio.get<dynamic>(
        '/drafts',
        queryParameters: {'status': ?status},
      );
      final list = unwrapApiResponse(response) as List<dynamic>;
      return list
          .map(
            (item) =>
                TransactionDraftItem.fromJson(item as Map<String, dynamic>),
          )
          .toList();
    } on DioException catch (err) {
      throw mapDioException(err);
    }
  }

  @override
  Future<TransactionDraftItem> approveDraft({
    required String draftId,
    required String categoryId,
    String? merchant,
    double? amount,
    String? description,
  }) async {
    try {
      final response = await _dio.post<dynamic>(
        '/drafts/$draftId/approve',
        data: {
          'category_id': categoryId,
          if (merchant != null && merchant.trim().isNotEmpty)
            'merchant': merchant.trim(),
          if (amount != null) 'amount': amount.toStringAsFixed(2),
          if (description != null && description.trim().isNotEmpty)
            'description': description.trim(),
        },
      );
      final data = unwrapApiResponse(response) as Map<String, dynamic>;
      return TransactionDraftItem.fromJson(
        data['draft'] as Map<String, dynamic>,
      );
    } on DioException catch (err) {
      throw mapDioException(err);
    }
  }

  @override
  Future<TransactionDraftItem> rejectDraft(String draftId) async {
    try {
      final response = await _dio.post<dynamic>('/drafts/$draftId/reject');
      final data = unwrapApiResponse(response) as Map<String, dynamic>;
      return TransactionDraftItem.fromJson(data);
    } on DioException catch (err) {
      throw mapDioException(err);
    }
  }
}
