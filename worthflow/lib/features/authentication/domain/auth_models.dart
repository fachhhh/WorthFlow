class ActiveMembership {
  const ActiveMembership({
    required this.id,
    required this.familyId,
    required this.displayName,
    required this.role,
    required this.joinedAt,
  });

  factory ActiveMembership.fromJson(Map<String, dynamic> json) {
    return ActiveMembership(
      id: json['id'] as String,
      familyId: json['family_id'] as String,
      displayName: json['display_name'] as String,
      role: json['role'] as String,
      joinedAt: DateTime.parse(json['joined_at'] as String),
    );
  }

  final String id;
  final String familyId;
  final String displayName;
  final String role;
  final DateTime joinedAt;

  bool get isOwner => role == 'owner';
}

class UserProfile {
  const UserProfile({
    required this.id,
    required this.authUserId,
    required this.email,
    required this.status,
    required this.createdAt,
    this.activeMembership,
  });

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    final membershipJson = json['active_membership'];
    return UserProfile(
      id: json['id'] as String,
      authUserId: json['auth_user_id'] as String,
      email: json['email'] as String,
      status: json['status'] as String,
      createdAt: DateTime.parse(json['created_at'] as String),
      activeMembership: membershipJson is Map<String, dynamic>
          ? ActiveMembership.fromJson(membershipJson)
          : null,
    );
  }

  final String id;
  final String authUserId;
  final String email;
  final String status;
  final DateTime createdAt;
  final ActiveMembership? activeMembership;

  bool get hasActiveFamily => activeMembership != null;
}

enum AuthStatus { unknown, unauthenticated, authenticated }

class AuthState {
  const AuthState({
    this.status = AuthStatus.unknown,
    this.user,
    this.isLoading = false,
    this.errorMessage,
  });

  final AuthStatus status;
  final UserProfile? user;
  final bool isLoading;
  final String? errorMessage;

  AuthState copyWith({
    AuthStatus? status,
    UserProfile? user,
    bool clearUser = false,
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
  }) {
    return AuthState(
      status: status ?? this.status,
      user: clearUser ? null : (user ?? this.user),
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}
