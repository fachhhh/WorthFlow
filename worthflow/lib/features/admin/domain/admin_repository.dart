import 'admin_models.dart';

abstract class AdminRepository {
  Future<AdminOverview> fetchOverview();
  Future<String> exportTransactionsCsv();
  Future<int> exportTransactionsXlsxBytes();
  Future<SheetsSyncResult> syncGoogleSheets(String spreadsheetId);
}
