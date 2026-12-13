import 'package:dio/dio.dart';

import '../../../core/network/api_client.dart';
import '../../transactions/domain/transaction_models.dart';

abstract class SyncRemoteClient {
  Future<List<CategoryItem>> fetchCategories();
  Future<List<TransactionItem>> fetchTransactions();
  Future<TransactionItem> createTransaction(Map<String, dynamic> payload);
  Future<TransactionItem> updateTransaction(
    String remoteId,
    Map<String, dynamic> payload,
  );
  Future<void> deleteTransaction(String remoteId);
}

class DioSyncRemoteClient implements SyncRemoteClient {
  DioSyncRemoteClient(this._dio);

  final Dio _dio;

  @override
  Future<List<CategoryItem>> fetchCategories() async {
    try {
      final response = await _dio.get<dynamic>('/categories');
      final list = unwrapApiResponse(response) as List<dynamic>;
      return list
          .map((item) => CategoryItem.fromJson(item as Map<String, dynamic>))
          .toList();
    } on DioException catch (err) {
      throw mapDioException(err);
    }
  }

  @override
  Future<List<TransactionItem>> fetchTransactions() async {
    try {
      final response = await _dio.get<dynamic>(
        '/transactions',
        queryParameters: const {'page': 1, 'limit': 100},
      );
      final data = unwrapApiResponse(response) as Map<String, dynamic>;
      final items = data['items'] as List<dynamic>;
      return items
          .map(
            (item) =>
                TransactionItem.fromRemoteJson(item as Map<String, dynamic>),
          )
          .toList();
    } on DioException catch (err) {
      throw mapDioException(err);
    }
  }

  @override
  Future<TransactionItem> createTransaction(
    Map<String, dynamic> payload,
  ) async {
    try {
      final response = await _dio.post<dynamic>('/transactions', data: payload);
      final data = unwrapApiResponse(response) as Map<String, dynamic>;
      return TransactionItem.fromRemoteJson(data);
    } on DioException catch (err) {
      throw mapDioException(err);
    }
  }

  @override
  Future<TransactionItem> updateTransaction(
    String remoteId,
    Map<String, dynamic> payload,
  ) async {
    try {
      final response = await _dio.patch<dynamic>(
        '/transactions/$remoteId',
        data: payload,
      );
      final data = unwrapApiResponse(response) as Map<String, dynamic>;
      return TransactionItem.fromRemoteJson(data);
    } on DioException catch (err) {
      throw mapDioException(err);
    }
  }

  @override
  Future<void> deleteTransaction(String remoteId) async {
    try {
      final response = await _dio.delete<dynamic>('/transactions/$remoteId');
      unwrapApiResponse(response);
    } on DioException catch (err) {
      throw mapDioException(err);
    }
  }
}
