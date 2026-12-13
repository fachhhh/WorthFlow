class TransactionDraftItem {
  const TransactionDraftItem({
    required this.id,
    required this.sourceType,
    required this.amount,
    required this.transactionDate,
    required this.status,
    this.merchant,
    this.suggestedCategoryId,
    this.description,
  });

  factory TransactionDraftItem.fromJson(Map<String, dynamic> json) {
    final rawAmount = json['amount'];
    final parsedAmount = rawAmount is num
        ? rawAmount.toDouble()
        : double.parse(rawAmount.toString());

    return TransactionDraftItem(
      id: json['id'] as String,
      sourceType: (json['source_type'] as String?) ?? 'ocr',
      merchant: json['merchant'] as String?,
      amount: parsedAmount,
      transactionDate: DateTime.parse(json['transaction_date'] as String),
      suggestedCategoryId: json['suggested_category_id'] as String?,
      description: json['description'] as String?,
      status: (json['status'] as String?) ?? 'pending_review',
    );
  }

  final String id;
  final String sourceType;
  final String? merchant;
  final double amount;
  final DateTime transactionDate;
  final String? suggestedCategoryId;
  final String? description;
  final String status;

  bool get isPending => status == 'pending_review';
}

class OcrDraftsState {
  const OcrDraftsState({
    this.drafts = const [],
    this.isLoading = false,
    this.isExtracting = false,
    this.errorMessage,
  });

  final List<TransactionDraftItem> drafts;
  final bool isLoading;
  final bool isExtracting;
  final String? errorMessage;

  List<TransactionDraftItem> get pendingDrafts =>
      drafts.where((d) => d.isPending).toList();

  OcrDraftsState copyWith({
    List<TransactionDraftItem>? drafts,
    bool? isLoading,
    bool? isExtracting,
    String? errorMessage,
    bool clearError = false,
  }) {
    return OcrDraftsState(
      drafts: drafts ?? this.drafts,
      isLoading: isLoading ?? this.isLoading,
      isExtracting: isExtracting ?? this.isExtracting,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}
