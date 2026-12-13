import 'email_models.dart';

abstract class EmailRepository {
  Future<List<EmailAccountItem>> fetchAccounts();

  Future<EmailAccountItem> addAccount({
    required String emailAddress,
    String provider = 'gmail',
  });

  Future<void> deleteAccount(String accountId);

  Future<EmailSyncResult> syncMessages({
    required String accountId,
    required List<Map<String, dynamic>> messages,
  });

  Future<List<EmailMessageItem>> fetchMessages();
}
