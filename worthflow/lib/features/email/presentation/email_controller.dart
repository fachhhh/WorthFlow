import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../data/email_repository_impl.dart';
import '../domain/email_models.dart';
import '../domain/email_repository.dart';

final emailRepositoryProvider = Provider<EmailRepository>((ref) {
  return EmailRepositoryImpl(ref.watch(dioProvider));
});

class EmailController extends StateNotifier<EmailIngestionState> {
  EmailController(this._repository) : super(const EmailIngestionState());

  final EmailRepository _repository;

  Future<void> loadAll() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final accounts = await _repository.fetchAccounts();
      final messages = await _repository.fetchMessages();
      state = EmailIngestionState(
        accounts: accounts,
        messages: messages,
        lastResult: state.lastResult,
        isLoading: false,
      );
    } on ApiException catch (err) {
      state = state.copyWith(isLoading: false, errorMessage: err.message);
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Failed to load email ingestion data.',
      );
    }
  }

  Future<bool> connectAccount(String emailAddress) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final account = await _repository.addAccount(emailAddress: emailAddress);
      state = state.copyWith(
        accounts: [account, ...state.accounts],
        isLoading: false,
      );
      return true;
    } on ApiException catch (err) {
      state = state.copyWith(isLoading: false, errorMessage: err.message);
      return false;
    }
  }

  Future<void> disconnectAccount(String accountId) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      await _repository.deleteAccount(accountId);
      state = state.copyWith(
        accounts: state.accounts.where((a) => a.id != accountId).toList(),
        isLoading: false,
      );
    } on ApiException catch (err) {
      state = state.copyWith(isLoading: false, errorMessage: err.message);
    }
  }

  Future<EmailSyncResult?> ingestSampleOrCustomMessage({
    required String accountId,
    required String providerMessageId,
    required String sender,
    required String subject,
    required String body,
  }) async {
    state = state.copyWith(isSyncing: true, clearError: true);
    try {
      final result = await _repository.syncMessages(
        accountId: accountId,
        messages: [
          {
            'provider_message_id': providerMessageId,
            'sender': sender,
            'subject': subject,
            'body': body,
            'received_at': DateTime.now().toUtc().toIso8601String(),
          },
        ],
      );
      final messages = await _repository.fetchMessages();
      state = state.copyWith(
        messages: messages,
        lastResult: result,
        isSyncing: false,
      );
      return result;
    } on ApiException catch (err) {
      state = state.copyWith(isSyncing: false, errorMessage: err.message);
      return null;
    }
  }
}

final emailControllerProvider =
    StateNotifierProvider<EmailController, EmailIngestionState>((ref) {
  return EmailController(ref.watch(emailRepositoryProvider));
});
