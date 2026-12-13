class FamilyWorkspace {
  const FamilyWorkspace({
    required this.id,
    required this.name,
    required this.currencyCode,
    required this.createdAt,
    required this.updatedAt,
  });

  factory FamilyWorkspace.fromJson(Map<String, dynamic> json) {
    return FamilyWorkspace(
      id: json['id'] as String,
      name: json['name'] as String,
      currencyCode: json['currency_code'] as String,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
    );
  }

  final String id;
  final String name;
  final String currencyCode;
  final DateTime createdAt;
  final DateTime updatedAt;
}

class FamilyMember {
  const FamilyMember({
    required this.id,
    required this.familyId,
    required this.displayName,
    required this.role,
    required this.isArchived,
    required this.joinedAt,
    this.userId,
  });

  factory FamilyMember.fromJson(Map<String, dynamic> json) {
    return FamilyMember(
      id: json['id'] as String,
      familyId: json['family_id'] as String,
      userId: json['user_id'] as String?,
      displayName: json['display_name'] as String,
      role: json['role'] as String,
      isArchived: json['is_archived'] as bool,
      joinedAt: DateTime.parse(json['joined_at'] as String),
    );
  }

  final String id;
  final String familyId;
  final String? userId;
  final String displayName;
  final String role;
  final bool isArchived;
  final DateTime joinedAt;
}

class FamilyWorkspaceState {
  const FamilyWorkspaceState({
    this.family,
    this.members = const [],
    this.isLoading = false,
    this.errorMessage,
  });

  final FamilyWorkspace? family;
  final List<FamilyMember> members;
  final bool isLoading;
  final String? errorMessage;

  FamilyWorkspaceState copyWith({
    FamilyWorkspace? family,
    List<FamilyMember>? members,
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
  }) {
    return FamilyWorkspaceState(
      family: family ?? this.family,
      members: members ?? this.members,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}
