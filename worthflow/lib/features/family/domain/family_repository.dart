import 'family_models.dart';

abstract class FamilyRepository {
  Future<FamilyWorkspace> createFamily({
    required String name,
    required String currencyCode,
    required String ownerDisplayName,
  });

  Future<FamilyWorkspace> fetchFamily();

  Future<List<FamilyMember>> fetchMembers();

  Future<FamilyMember> addMember({
    required String displayName,
    required String role,
    String? userId,
  });

  Future<void> archiveMember(String memberId);
}
