import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:worthflow/core/network/api_client.dart';
import 'package:worthflow/core/network/api_exception.dart';

void main() {
  group('unwrapApiResponse', () {
    test('returns data when success is true', () {
      final response = Response<dynamic>(
        requestOptions: RequestOptions(path: '/admin/health'),
        statusCode: 200,
        data: {
          'success': true,
          'data': {'status': 'healthy'},
          'message': null,
        },
      );

      final result = unwrapApiResponse(response);
      expect(result, {'status': 'healthy'});
    });

    test('throws ApiException when success is false', () {
      final response = Response<dynamic>(
        requestOptions: RequestOptions(path: '/family'),
        statusCode: 404,
        data: {
          'success': false,
          'error': {
            'code': 'RESOURCE_NOT_FOUND',
            'message': 'Family not found.',
          },
        },
      );

      expect(
        () => unwrapApiResponse(response),
        throwsA(
          isA<ApiException>()
              .having((e) => e.code, 'code', 'RESOURCE_NOT_FOUND')
              .having((e) => e.message, 'message', 'Family not found.'),
        ),
      );
    });
  });
}
