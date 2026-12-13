import 'package:dio/dio.dart';

import '../../../core/network/api_client.dart';
import '../domain/email_models.dart';
import '../domain/email_repository.dart';

class EmailRepositoryImpl implements EmailRepository {
  EmailRepositoryImpl(this._dio);

  final Dio _dio;

  @override
  Future<List<EmailAccountItem>> fetchAccounts() async {
    try {
      final response = await _dio.get<dynamic>('/email/accounts');
      final list = unwrapApiResponse(response) as List<dynamic>;
      return list
          .map(
            (item) => EmailAccountItem.fromJson(item as Map<String, dynamic>),
          )
          .toList();
    } on DioException catch (err) {
      throw mapDioException(err);
    }
  }

  @override
  Future<EmailAccountItem> addAccount({
    required String emailAddress,
    String provider = 'gmail',
  }) async {
    try {
      final response = await _dio.post<dynamic>(
        '/email/accounts',
        data: {
          'email_address': emailAddress.trim(),
          'provider': provider,
        },
      );
      final data = unwrapApiResponse(response) as Map<String, dynamic>;
      return EmailAccountItem.fromJson(data);
    } on DioException catch (err) {
      throw mapDioException(err);
    }
  }

  @override
  Future<void> deleteAccount(String accountId) async {
    try {
      final response = await _dio.delete<dynamic>('/email/accounts/$accountId');
      unwrapApiResponse(response);
    } on DioException catch (err) {
      throw mapDioException(err);
    }
  }

  @override
  Future<EmailSyncResult> syncMessages({
    required String accountId,
    required List<Map<String, dynamic>> messages,
  }) async {
    try {
      final response = await _dio.post<dynamic>(
        '/email/sync',
        data: {
          'email_account_id': accountId,
          'messages': messages,
        },
      );
      final data = unwrapApiResponse(response) as Map<String, dynamic>;
      return EmailSyncResult.fromJson(data);
    } on DioException catch (err) {
      throw mapDioException(err);
    }
  }

  @override
  Future<List<EmailMessageItem>> fetchMessages() async {
    try {
      final response = await _dio.get<dynamic>('/email/messages');
      final list = unwrapApiResponse(response) as List<dynamic>;
      return list
          .map(
            (item) => EmailMessageItem.fromJson(item as Map<String, dynamic>),
          )
          .toList();
    } on DioException catch (err) {
      throw mapDioException(err);
    }
  }
}
