import 'admin_models.dart';

abstract class AdminRepository {
  Future<AdminOverview> fetchOverview();
  Future<String> exportTransactionsCsv();
  Future<List<int>> exportTransactionsXlsx();
  Future<SheetsSyncResult> syncGoogleSheets(String spreadsheetId);
}
