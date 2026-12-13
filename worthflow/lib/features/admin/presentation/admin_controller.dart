import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/utils/file_downloader.dart';
import '../data/admin_repository_impl.dart';
import '../domain/admin_models.dart';
import '../domain/admin_repository.dart';

final adminRepositoryProvider = Provider<AdminRepository>((ref) {
  return AdminRepositoryImpl(ref.watch(dioProvider));
});

class AdminController extends StateNotifier<AdminState> {
  AdminController(this._repository) : super(const AdminState());

  final AdminRepository _repository;

  Future<void> loadOverview() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final overview = await _repository.fetchOverview();
      state = AdminState(
        overview: overview,
        isLoading: false,
        statusMessage: state.statusMessage,
      );
    } on ApiException catch (err) {
      state = state.copyWith(isLoading: false, errorMessage: err.message);
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Failed to load admin overview.',
      );
    }
  }

  Future<void> exportCsv() async {
    state = state.copyWith(isLoading: true, clearError: true, clearStatus: true);
    try {
      final csv = await _repository.exportTransactionsCsv();
      final lines = csv.trim().isEmpty ? 0 : csv.trim().split('\n').length - 1;
      await triggerFileDownload(
        bytes: Uint8List.fromList(utf8.encode(csv)),
        filename: 'worthflow-transactions.csv',
        mimeType: 'text/csv;charset=utf-8',
      );
      state = state.copyWith(
        isLoading: false,
        statusMessage: 'CSV exported ($lines rows).',
      );
    } on ApiException catch (err) {
      state = state.copyWith(isLoading: false, errorMessage: err.message);
    }
  }

  Future<void> exportExcel() async {
    state = state.copyWith(isLoading: true, clearError: true, clearStatus: true);
    try {
      final bytes = await _repository.exportTransactionsXlsx();
      await triggerFileDownload(
        bytes: Uint8List.fromList(bytes),
        filename: 'worthflow-report.xlsx',
        mimeType:
            'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      );
      state = state.copyWith(
        isLoading: false,
        statusMessage: 'Excel workbook exported (${bytes.length} bytes).',
      );
    } on ApiException catch (err) {
      state = state.copyWith(isLoading: false, errorMessage: err.message);
    }
  }

  Future<void> syncSheets(String spreadsheetId) async {
    state = state.copyWith(isLoading: true, clearError: true, clearStatus: true);
    try {
      final result = await _repository.syncGoogleSheets(spreadsheetId);
      final modeSuffix = result.mode == 'prepared_snapshot'
          ? ' (snapshot prepared — connect Google OAuth for live push)'
          : '';
      state = state.copyWith(
        isLoading: false,
        statusMessage:
            'Synced to Sheets: ${result.transactionsPushed} transactions, '
            '${result.assetsPushed} assets.$modeSuffix',
      );
      await loadOverview();
    } on ApiException catch (err) {
      state = state.copyWith(isLoading: false, errorMessage: err.message);
    }
  }
}

final adminControllerProvider =
    StateNotifierProvider<AdminController, AdminState>((ref) {
  return AdminController(ref.watch(adminRepositoryProvider));
});
