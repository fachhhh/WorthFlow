import 'package:dio/dio.dart';

import '../../../core/network/api_client.dart';
import '../domain/asset_models.dart';
import '../domain/asset_repository.dart';

class AssetRepositoryImpl implements AssetRepository {
  AssetRepositoryImpl(this._dio);

  final Dio _dio;

  @override
  Future<List<AssetItem>> fetchAssets() async {
    try {
      final response = await _dio.get<dynamic>('/assets');
      final list = unwrapApiResponse(response) as List<dynamic>;
      return list
          .map((item) => AssetItem.fromJson(item as Map<String, dynamic>))
          .toList();
    } on DioException catch (err) {
      throw mapDioException(err);
    }
  }

  @override
  Future<AssetSummary> fetchSummary() async {
    try {
      final response = await _dio.get<dynamic>('/assets/summary');
      final data = unwrapApiResponse(response) as Map<String, dynamic>;
      return AssetSummary.fromJson(data);
    } on DioException catch (err) {
      throw mapDioException(err);
    }
  }

  @override
  Future<AssetItem> createAsset({
    required String name,
    required String assetType,
    required double initialBalance,
    String? institution,
    String currencyCode = 'IDR',
  }) async {
    try {
      final cleanInst = institution?.trim();
      final response = await _dio.post<dynamic>(
        '/assets',
        data: {
          'name': name.trim(),
          'asset_type': assetType,
          'initial_balance': initialBalance.toStringAsFixed(2),
          'currency_code': currencyCode.trim().toUpperCase(),
          if (cleanInst != null && cleanInst.isNotEmpty)
            'institution': cleanInst,
        },
      );
      final data = unwrapApiResponse(response) as Map<String, dynamic>;
      return AssetItem.fromJson(data);
    } on DioException catch (err) {
      throw mapDioException(err);
    }
  }

  @override
  Future<AssetValuationItem> addValuation({
    required String assetId,
    required double valuationAmount,
    required DateTime valuationDate,
    String? notes,
  }) async {
    try {
      final cleanNotes = notes?.trim();
      final response = await _dio.post<dynamic>(
        '/assets/$assetId/valuations',
        data: {
          'valuation_amount': valuationAmount.toStringAsFixed(2),
          'valuation_date': valuationDate.toUtc().toIso8601String(),
          if (cleanNotes != null && cleanNotes.isNotEmpty) 'notes': cleanNotes,
        },
      );
      final data = unwrapApiResponse(response) as Map<String, dynamic>;
      return AssetValuationItem.fromJson(data);
    } on DioException catch (err) {
      throw mapDioException(err);
    }
  }

  @override
  Future<void> archiveAsset(String assetId) async {
    try {
      final response = await _dio.delete<dynamic>('/assets/$assetId');
      unwrapApiResponse(response);
    } on DioException catch (err) {
      throw mapDioException(err);
    }
  }
}
