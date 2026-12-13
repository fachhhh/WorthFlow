import '../../sync/domain/sync_models.dart';

class CategoryItem {
  const CategoryItem({
    required this.id,
    required this.familyId,
    required this.name,
    required this.type,
    required this.isArchived,
    required this.updatedAt,
    this.icon,
    this.color,
  });

  factory CategoryItem.fromJson(Map<String, dynamic> json) {
    return CategoryItem(
      id: json['id'] as String,
      familyId: json['family_id'] as String,
      name: json['name'] as String,
      type: json['type'] as String,
      icon: json['icon'] as String?,
      color: json['color'] as String?,
      isArchived: (json['is_archived'] as bool?) ?? false,
      updatedAt: DateTime.parse(json['updated_at'] as String),
    );
  }

  final String id;
  final String familyId;
  final String name;
  final String type;
  final String? icon;
  final String? color;
  final bool isArchived;
  final DateTime updatedAt;
}

class TransactionItem {
  const TransactionItem({
    required this.id,
    required this.familyId,
    required this.memberId,
    required this.categoryId,
    required this.transactionType,
    required this.source,
    required this.amount,
    required this.transactionDate,
    required this.isArchived,
    required this.syncStatus,
    required this.createdAt,
    required this.updatedAt,
    this.remoteId,
    this.merchant,
    this.description,
  });

  factory TransactionItem.fromRemoteJson(Map<String, dynamic> json) {
    final id = json['id'] as String;
    final rawAmount = json['amount'];
    final parsedAmount = rawAmount is num
        ? rawAmount.toDouble()
        : double.parse(rawAmount.toString());

    return TransactionItem(
      id: id,
      remoteId: id,
      familyId: json['family_id'] as String,
      memberId: json['member_id'] as String,
      categoryId: json['category_id'] as String,
      transactionType: json['transaction_type'] as String,
      source: (json['source'] as String?) ?? 'manual',
      amount: parsedAmount,
      transactionDate: DateTime.parse(json['transaction_date'] as String),
      merchant: json['merchant'] as String?,
      description: json['description'] as String?,
      isArchived: (json['is_archived'] as bool?) ?? false,
      syncStatus: EntitySyncStatus.synced,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
    );
  }

  final String id;
  final String? remoteId;
  final String familyId;
  final String memberId;
  final String categoryId;
  final String transactionType;
  final String source;
  final double amount;
  final DateTime transactionDate;
  final String? merchant;
  final String? description;
  final bool isArchived;
  final EntitySyncStatus syncStatus;
  final DateTime createdAt;
  final DateTime updatedAt;

  TransactionItem copyWith({
    String? remoteId,
    String? categoryId,
    String? transactionType,
    double? amount,
    DateTime? transactionDate,
    String? merchant,
    String? description,
    bool? isArchived,
    EntitySyncStatus? syncStatus,
    DateTime? updatedAt,
  }) {
    return TransactionItem(
      id: id,
      remoteId: remoteId ?? this.remoteId,
      familyId: familyId,
      memberId: memberId,
      categoryId: categoryId ?? this.categoryId,
      transactionType: transactionType ?? this.transactionType,
      source: source,
      amount: amount ?? this.amount,
      transactionDate: transactionDate ?? this.transactionDate,
      merchant: merchant ?? this.merchant,
      description: description ?? this.description,
      isArchived: isArchived ?? this.isArchived,
      syncStatus: syncStatus ?? this.syncStatus,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

class DashboardSummary {
  const DashboardSummary({
    required this.totalIncome,
    required this.totalExpense,
    required this.recentTransactions,
  });

  factory DashboardSummary.fromTransactions(List<TransactionItem> items) {
    var income = 0.0;
    var expense = 0.0;
    final active = items.where((item) => !item.isArchived).toList()
      ..sort((a, b) => b.transactionDate.compareTo(a.transactionDate));

    for (final tx in active) {
      if (tx.transactionType == 'income') {
        income += tx.amount;
      } else if (tx.transactionType == 'expense') {
        expense += tx.amount;
      }
    }

    return DashboardSummary(
      totalIncome: income,
      totalExpense: expense,
      recentTransactions: active,
    );
  }

  final double totalIncome;
  final double totalExpense;
  final List<TransactionItem> recentTransactions;

  double get netCashFlow => totalIncome - totalExpense;
}
