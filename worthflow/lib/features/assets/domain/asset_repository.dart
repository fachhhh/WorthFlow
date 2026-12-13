import 'asset_models.dart';

abstract class AssetRepository {
  Future<List<AssetItem>> fetchAssets();

  Future<AssetSummary> fetchSummary();

  Future<AssetItem> createAsset({
    required String name,
    required String assetType,
    required double initialBalance,
    String? institution,
    String currencyCode = 'IDR',
  });

  Future<AssetValuationItem> addValuation({
    required String assetId,
    required double valuationAmount,
    required DateTime valuationDate,
    String? notes,
  });

  Future<void> archiveAsset(String assetId);
}
