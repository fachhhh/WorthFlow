import 'package:dio/dio.dart';

import '../../../core/network/api_client.dart';
import '../domain/admin_models.dart';
import '../domain/admin_repository.dart';

class AdminRepositoryImpl implements AdminRepository {
  AdminRepositoryImpl(this._dio);

  final Dio _dio;

  @override
  Future<AdminOverview> fetchOverview() async {
    try {
      final response = await _dio.get<dynamic>('/admin/overview');
      final data = unwrapApiResponse(response) as Map<String, dynamic>;
      return AdminOverview.fromJson(data);
    } on DioException catch (err) {
      throw mapDioException(err);
    }
  }

  @override
  Future<String> exportTransactionsCsv() async {
    try {
      final response = await _dio.get<String>(
        '/export/transactions.csv',
        options: Options(responseType: ResponseType.plain),
      );
      return response.data ?? '';
    } on DioException catch (err) {
      throw mapDioException(err);
    }
  }

  @override
  Future<List<int>> exportTransactionsXlsx() async {
    try {
      final response = await _dio.get<List<int>>(
        '/export/transactions.xlsx',
        options: Options(responseType: ResponseType.bytes),
      );
      return response.data ?? const <int>[];
    } on DioException catch (err) {
      throw mapDioException(err);
    }
  }

  @override
  Future<SheetsSyncResult> syncGoogleSheets(String spreadsheetId) async {
    try {
      final response = await _dio.post<dynamic>(
        '/export/google-sheets',
        data: {'spreadsheet_id': spreadsheetId.trim()},
      );
      final data = unwrapApiResponse(response) as Map<String, dynamic>;
      return SheetsSyncResult.fromJson(data);
    } on DioException catch (err) {
      throw mapDioException(err);
    }
  }
}
