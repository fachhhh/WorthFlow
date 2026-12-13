class AuditLogItem {
  const AuditLogItem({
    required this.id,
    required this.entityType,
    required this.entityId,
    required this.action,
    required this.createdAt,
  });

  factory AuditLogItem.fromJson(Map<String, dynamic> json) {
    return AuditLogItem(
      id: json['id'] as String,
      entityType: json['entity_type'] as String,
      entityId: json['entity_id'] as String,
      action: json['action'] as String,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }

  final String id;
  final String entityType;
  final String entityId;
  final String action;
  final DateTime createdAt;
}

class AdminOverview {
  const AdminOverview({
    this.activeMembers = 0,
    this.activeTransactions = 0,
    this.activeAssets = 0,
    this.pendingDrafts = 0,
    this.connectedEmailAccounts = 0,
    this.recentAuditLogs = const [],
  });

  factory AdminOverview.fromJson(Map<String, dynamic> json) {
    final rawLogs = (json['recent_audit_logs'] as List<dynamic>?) ?? const [];
    return AdminOverview(
      activeMembers: (json['active_members'] as int?) ?? 0,
      activeTransactions: (json['active_transactions'] as int?) ?? 0,
      activeAssets: (json['active_assets'] as int?) ?? 0,
      pendingDrafts: (json['pending_drafts'] as int?) ?? 0,
      connectedEmailAccounts: (json['connected_email_accounts'] as int?) ?? 0,
      recentAuditLogs: rawLogs
          .map((item) => AuditLogItem.fromJson(item as Map<String, dynamic>))
          .toList(),
    );
  }

  final int activeMembers;
  final int activeTransactions;
  final int activeAssets;
  final int pendingDrafts;
  final int connectedEmailAccounts;
  final List<AuditLogItem> recentAuditLogs;
}

class SheetsSyncResult {
  const SheetsSyncResult({
    required this.spreadsheetId,
    required this.transactionsPushed,
    required this.assetsPushed,
    this.mode = 'prepared_snapshot',
  });

  factory SheetsSyncResult.fromJson(Map<String, dynamic> json) {
    return SheetsSyncResult(
      spreadsheetId: json['spreadsheet_id'] as String,
      transactionsPushed: (json['transactions_pushed'] as int?) ?? 0,
      assetsPushed: (json['assets_pushed'] as int?) ?? 0,
      mode: (json['mode'] as String?) ?? 'prepared_snapshot',
    );
  }

  final String spreadsheetId;
  final int transactionsPushed;
  final int assetsPushed;
  final String mode;
}

class AdminState {
  const AdminState({
    this.overview = const AdminOverview(),
    this.isLoading = false,
    this.statusMessage,
    this.errorMessage,
  });

  final AdminOverview overview;
  final bool isLoading;
  final String? statusMessage;
  final String? errorMessage;

  AdminState copyWith({
    AdminOverview? overview,
    bool? isLoading,
    String? statusMessage,
    bool clearStatus = false,
    String? errorMessage,
    bool clearError = false,
  }) {
    return AdminState(
      overview: overview ?? this.overview,
      isLoading: isLoading ?? this.isLoading,
      statusMessage:
          clearStatus ? null : (statusMessage ?? this.statusMessage),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}
