class EmailAccountItem {
  const EmailAccountItem({
    required this.id,
    required this.emailAddress,
    required this.provider,
    required this.isActive,
    this.lastSyncAt,
  });

  factory EmailAccountItem.fromJson(Map<String, dynamic> json) {
    final rawLastSync = json['last_sync_at'] as String?;
    return EmailAccountItem(
      id: json['id'] as String,
      emailAddress: json['email_address'] as String,
      provider: (json['provider'] as String?) ?? 'gmail',
      isActive: (json['is_active'] as bool?) ?? true,
      lastSyncAt: rawLastSync != null ? DateTime.parse(rawLastSync) : null,
    );
  }

  final String id;
  final String emailAddress;
  final String provider;
  final bool isActive;
  final DateTime? lastSyncAt;
}

class EmailMessageItem {
  const EmailMessageItem({
    required this.id,
    required this.emailAccountId,
    required this.providerMessageId,
    required this.sender,
    required this.subject,
    required this.receivedAt,
    required this.processingStatus,
    this.snippet,
  });

  factory EmailMessageItem.fromJson(Map<String, dynamic> json) {
    return EmailMessageItem(
      id: json['id'] as String,
      emailAccountId: json['email_account_id'] as String,
      providerMessageId: json['provider_message_id'] as String,
      sender: json['sender'] as String,
      subject: json['subject'] as String,
      snippet: json['snippet'] as String?,
      receivedAt: DateTime.parse(json['received_at'] as String),
      processingStatus: (json['processing_status'] as String?) ?? 'parsed',
    );
  }

  final String id;
  final String emailAccountId;
  final String providerMessageId;
  final String sender;
  final String subject;
  final String? snippet;
  final DateTime receivedAt;
  final String processingStatus;
}

class EmailSyncResult {
  const EmailSyncResult({
    required this.parsedCount,
    required this.ignoredCount,
    required this.skippedDuplicates,
  });

  factory EmailSyncResult.fromJson(Map<String, dynamic> json) {
    return EmailSyncResult(
      parsedCount: (json['parsed_count'] as int?) ?? 0,
      ignoredCount: (json['ignored_count'] as int?) ?? 0,
      skippedDuplicates: (json['skipped_duplicates'] as int?) ?? 0,
    );
  }

  final int parsedCount;
  final int ignoredCount;
  final int skippedDuplicates;
}

class EmailIngestionState {
  const EmailIngestionState({
    this.accounts = const [],
    this.messages = const [],
    this.lastResult,
    this.isLoading = false,
    this.isSyncing = false,
    this.errorMessage,
  });

  final List<EmailAccountItem> accounts;
  final List<EmailMessageItem> messages;
  final EmailSyncResult? lastResult;
  final bool isLoading;
  final bool isSyncing;
  final String? errorMessage;

  EmailIngestionState copyWith({
    List<EmailAccountItem>? accounts,
    List<EmailMessageItem>? messages,
    EmailSyncResult? lastResult,
    bool? isLoading,
    bool? isSyncing,
    String? errorMessage,
    bool clearError = false,
  }) {
    return EmailIngestionState(
      accounts: accounts ?? this.accounts,
      messages: messages ?? this.messages,
      lastResult: lastResult ?? this.lastResult,
      isLoading: isLoading ?? this.isLoading,
      isSyncing: isSyncing ?? this.isSyncing,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}
