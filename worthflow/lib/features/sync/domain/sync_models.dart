enum SyncOperation { create, update, delete }

enum SyncQueueStatus { pending, processing, success, failed }

enum EntitySyncStatus { pending, syncing, synced, failed }

extension SyncOperationCodec on SyncOperation {
  String get wireValue => switch (this) {
        SyncOperation.create => 'CREATE',
        SyncOperation.update => 'UPDATE',
        SyncOperation.delete => 'DELETE',
      };

  static SyncOperation fromWire(String value) => switch (value.toUpperCase()) {
        'CREATE' => SyncOperation.create,
        'UPDATE' => SyncOperation.update,
        'DELETE' => SyncOperation.delete,
        _ => SyncOperation.create,
      };
}

extension SyncQueueStatusCodec on SyncQueueStatus {
  String get wireValue => switch (this) {
        SyncQueueStatus.pending => 'PENDING',
        SyncQueueStatus.processing => 'PROCESSING',
        SyncQueueStatus.success => 'SUCCESS',
        SyncQueueStatus.failed => 'FAILED',
      };

  static SyncQueueStatus fromWire(String value) =>
      switch (value.toUpperCase()) {
        'PENDING' => SyncQueueStatus.pending,
        'PROCESSING' => SyncQueueStatus.processing,
        'SUCCESS' => SyncQueueStatus.success,
        'FAILED' => SyncQueueStatus.failed,
        _ => SyncQueueStatus.pending,
      };
}

extension EntitySyncStatusCodec on EntitySyncStatus {
  String get wireValue => switch (this) {
        EntitySyncStatus.pending => 'pending',
        EntitySyncStatus.syncing => 'syncing',
        EntitySyncStatus.synced => 'synced',
        EntitySyncStatus.failed => 'failed',
      };

  static EntitySyncStatus fromWire(String value) =>
      switch (value.toLowerCase()) {
        'pending' => EntitySyncStatus.pending,
        'syncing' => EntitySyncStatus.syncing,
        'synced' => EntitySyncStatus.synced,
        'failed' => EntitySyncStatus.failed,
        _ => EntitySyncStatus.pending,
      };
}

class SyncQueueEntry {
  const SyncQueueEntry({
    required this.queueId,
    required this.entityType,
    required this.entityId,
    required this.operation,
    required this.payloadJson,
    required this.status,
    required this.retryCount,
    required this.createdAt,
    required this.updatedAt,
    this.lastError,
  });

  final String queueId;
  final String entityType;
  final String entityId;
  final SyncOperation operation;
  final String payloadJson;
  final SyncQueueStatus status;
  final int retryCount;
  final String? lastError;
  final DateTime createdAt;
  final DateTime updatedAt;

  SyncQueueEntry copyWith({
    SyncQueueStatus? status,
    int? retryCount,
    String? lastError,
    bool clearError = false,
    DateTime? updatedAt,
  }) {
    return SyncQueueEntry(
      queueId: queueId,
      entityType: entityType,
      entityId: entityId,
      operation: operation,
      payloadJson: payloadJson,
      status: status ?? this.status,
      retryCount: retryCount ?? this.retryCount,
      lastError: clearError ? null : (lastError ?? this.lastError),
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

class SyncSummary {
  const SyncSummary({
    this.pendingCount = 0,
    this.failedCount = 0,
    this.isSyncing = false,
    this.lastSyncedAt,
    this.lastError,
  });

  final int pendingCount;
  final int failedCount;
  final bool isSyncing;
  final DateTime? lastSyncedAt;
  final String? lastError;

  String get displayLabel {
    if (isSyncing) return 'Syncing...';
    if (failedCount > 0) return 'Failed ($failedCount)';
    if (pendingCount > 0) return 'Pending ($pendingCount)';
    return 'Synced';
  }

  SyncSummary copyWith({
    int? pendingCount,
    int? failedCount,
    bool? isSyncing,
    DateTime? lastSyncedAt,
    String? lastError,
    bool clearError = false,
  }) {
    return SyncSummary(
      pendingCount: pendingCount ?? this.pendingCount,
      failedCount: failedCount ?? this.failedCount,
      isSyncing: isSyncing ?? this.isSyncing,
      lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
      lastError: clearError ? null : (lastError ?? this.lastError),
    );
  }
}
