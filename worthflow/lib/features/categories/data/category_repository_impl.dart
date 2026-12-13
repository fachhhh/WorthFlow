import 'package:dio/dio.dart';

import '../../../core/network/api_client.dart';
import '../../transactions/domain/transaction_models.dart';
import '../domain/category_repository.dart';

class CategoryRepositoryImpl implements CategoryRepository {
  CategoryRepositoryImpl(this._dio);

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
  Future<CategoryItem> createCategory({
    required String name,
    required String type,
  }) async {
    try {
      final response = await _dio.post<dynamic>(
        '/categories',
        data: {'name': name.trim(), 'type': type},
      );
      final data = unwrapApiResponse(response) as Map<String, dynamic>;
      return CategoryItem.fromJson(data);
    } on DioException catch (err) {
      throw mapDioException(err);
    }
  }

  @override
  Future<void> archiveCategory(String categoryId) async {
    try {
      final response = await _dio.delete<dynamic>('/categories/$categoryId');
      unwrapApiResponse(response);
    } on DioException catch (err) {
      throw mapDioException(err);
    }
  }
}
