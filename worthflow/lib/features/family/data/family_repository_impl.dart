import 'package:dio/dio.dart';

import '../../../core/network/api_client.dart';
import '../domain/family_models.dart';
import '../domain/family_repository.dart';

class FamilyRepositoryImpl implements FamilyRepository {
  FamilyRepositoryImpl(this._dio);

  final Dio _dio;

  @override
  Future<FamilyWorkspace> createFamily({
    required String name,
    required String currencyCode,
    required String ownerDisplayName,
  }) async {
    try {
      final response = await _dio.post<dynamic>(
        '/family',
        data: {
          'name': name.trim(),
          'currency_code': currencyCode.trim().toUpperCase(),
          'owner_display_name': ownerDisplayName.trim(),
        },
      );
      final data = unwrapApiResponse(response) as Map<String, dynamic>;
      return FamilyWorkspace.fromJson(data);
    } on DioException catch (err) {
      throw mapDioException(err);
    }
  }

  @override
  Future<FamilyWorkspace> fetchFamily() async {
    try {
      final response = await _dio.get<dynamic>('/family');
      final data = unwrapApiResponse(response) as Map<String, dynamic>;
      return FamilyWorkspace.fromJson(data);
    } on DioException catch (err) {
      throw mapDioException(err);
    }
  }

  @override
  Future<List<FamilyMember>> fetchMembers() async {
    try {
      final response = await _dio.get<dynamic>('/family/members');
      final list = unwrapApiResponse(response) as List<dynamic>;
      return list
          .map((item) => FamilyMember.fromJson(item as Map<String, dynamic>))
          .toList();
    } on DioException catch (err) {
      throw mapDioException(err);
    }
  }

  @override
  Future<FamilyMember> addMember({
    required String displayName,
    required String role,
    String? userId,
  }) async {
    try {
      final response = await _dio.post<dynamic>(
        '/family/members',
        data: {
          'display_name': displayName.trim(),
          'role': role,
          if (userId != null && userId.isNotEmpty) 'user_id': userId,
        },
      );
      final data = unwrapApiResponse(response) as Map<String, dynamic>;
      return FamilyMember.fromJson(data);
    } on DioException catch (err) {
      throw mapDioException(err);
    }
  }

  @override
  Future<void> archiveMember(String memberId) async {
    try {
      final response = await _dio.delete<dynamic>('/family/members/$memberId');
      unwrapApiResponse(response);
    } on DioException catch (err) {
      throw mapDioException(err);
    }
  }
}
