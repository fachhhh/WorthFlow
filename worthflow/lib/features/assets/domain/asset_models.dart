const List<String> supportedAssetTypes = [
  'cash',
  'bank',
  'ewallet',
  'gold',
  'crypto',
  'stock',
  'property',
  'loan',
];

class AssetItem {
  const AssetItem({
    required this.id,
    required this.familyId,
    required this.name,
    required this.assetType,
    required this.initialBalance,
    required this.currentBalance,
    required this.currencyCode,
    required this.isArchived,
    required this.updatedAt,
    this.ownerMemberId,
    this.institution,
    this.accountNumberLast4,
  });

  factory AssetItem.fromJson(Map<String, dynamic> json) {
    double parseNum(dynamic value) =>
        value is num ? value.toDouble() : double.parse(value.toString());

    return AssetItem(
      id: json['id'] as String,
      familyId: json['family_id'] as String,
      ownerMemberId: json['owner_member_id'] as String?,
      name: json['name'] as String,
      assetType: json['asset_type'] as String,
      institution: json['institution'] as String?,
      accountNumberLast4: json['account_number_last4'] as String?,
      initialBalance: parseNum(json['initial_balance']),
      currentBalance: parseNum(json['current_balance']),
      currencyCode: (json['currency_code'] as String?) ?? 'IDR',
      isArchived: (json['is_archived'] as bool?) ?? false,
      updatedAt: DateTime.parse(json['updated_at'] as String),
    );
  }

  final String id;
  final String familyId;
  final String? ownerMemberId;
  final String name;
  final String assetType;
  final String? institution;
  final String? accountNumberLast4;
  final double initialBalance;
  final double currentBalance;
  final String currencyCode;
  final bool isArchived;
  final DateTime updatedAt;

  bool get isLiability => assetType == 'loan';

  AssetItem copyWith({
    double? currentBalance,
    bool? isArchived,
    DateTime? updatedAt,
  }) {
    return AssetItem(
      id: id,
      familyId: familyId,
      ownerMemberId: ownerMemberId,
      name: name,
      assetType: assetType,
      institution: institution,
      accountNumberLast4: accountNumberLast4,
      initialBalance: initialBalance,
      currentBalance: currentBalance ?? this.currentBalance,
      currencyCode: currencyCode,
      isArchived: isArchived ?? this.isArchived,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

class AssetSummary {
  const AssetSummary({
    this.totalAssets = 0,
    this.totalLiabilities = 0,
    this.netWorth = 0,
    this.assetCount = 0,
    this.byType = const {},
  });

  factory AssetSummary.fromJson(Map<String, dynamic> json) {
    double parseNum(dynamic value) =>
        value is num ? value.toDouble() : double.parse(value.toString());

    final rawByType = (json['by_type'] as Map<String, dynamic>?) ?? const {};
    final parsedByType = <String, double>{
      for (final entry in rawByType.entries) entry.key: parseNum(entry.value),
    };

    return AssetSummary(
      totalAssets: parseNum(json['total_assets']),
      totalLiabilities: parseNum(json['total_liabilities']),
      netWorth: parseNum(json['net_worth']),
      assetCount: (json['asset_count'] as int?) ?? 0,
      byType: parsedByType,
    );
  }

  factory AssetSummary.fromAssets(List<AssetItem> assets) {
    var totalAssets = 0.0;
    var totalLiabilities = 0.0;
    final byType = <String, double>{};

    final active = assets.where((a) => !a.isArchived).toList();
    for (final item in active) {
      byType[item.assetType] =
          (byType[item.assetType] ?? 0) + item.currentBalance;
      if (item.isLiability) {
        totalLiabilities += item.currentBalance;
      } else {
        totalAssets += item.currentBalance;
      }
    }

    return AssetSummary(
      totalAssets: totalAssets,
      totalLiabilities: totalLiabilities,
      netWorth: totalAssets - totalLiabilities,
      assetCount: active.length,
      byType: byType,
    );
  }

  final double totalAssets;
  final double totalLiabilities;
  final double netWorth;
  final int assetCount;
  final Map<String, double> byType;
}

class AssetValuationItem {
  const AssetValuationItem({
    required this.id,
    required this.assetId,
    required this.valuationAmount,
    required this.valuationDate,
    this.notes,
  });

  factory AssetValuationItem.fromJson(Map<String, dynamic> json) {
    final raw = json['valuation_amount'];
    return AssetValuationItem(
      id: json['id'] as String,
      assetId: json['asset_id'] as String,
      valuationAmount: raw is num ? raw.toDouble() : double.parse('$raw'),
      valuationDate: DateTime.parse(json['valuation_date'] as String),
      notes: json['notes'] as String?,
    );
  }

  final String id;
  final String assetId;
  final double valuationAmount;
  final DateTime valuationDate;
  final String? notes;
}

class AssetsState {
  const AssetsState({
    this.assets = const [],
    this.summary = const AssetSummary(),
    this.isLoading = false,
    this.errorMessage,
  });

  final List<AssetItem> assets;
  final AssetSummary summary;
  final bool isLoading;
  final String? errorMessage;

  AssetsState copyWith({
    List<AssetItem>? assets,
    AssetSummary? summary,
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
  }) {
    return AssetsState(
      assets: assets ?? this.assets,
      summary: summary ?? this.summary,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}
