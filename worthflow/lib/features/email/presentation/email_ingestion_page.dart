import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../authentication/presentation/auth_controller.dart';
import 'email_controller.dart';

class EmailIngestionPage extends ConsumerStatefulWidget {
  const EmailIngestionPage({super.key});

  @override
  ConsumerState<EmailIngestionPage> createState() => _EmailIngestionPageState();
}

class _EmailIngestionPageState extends ConsumerState<EmailIngestionPage> {
  final _emailController = TextEditingController();
  final _subjectController = TextEditingController(
    text: 'Top-up berhasil!',
  );
  final _bodyController = TextEditingController();
  String? _bodyError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(emailControllerProvider.notifier).loadAll();
    });
  }

  @override
  void dispose() {
    _emailController.dispose();
    _subjectController.dispose();
    _bodyController.dispose();
    super.dispose();
  }

  Future<void> _connectGmail() async {
    final addr = _emailController.text.trim();
    if (addr.isEmpty || !addr.contains('@')) return;
    final ok =
        await ref.read(emailControllerProvider.notifier).connectAccount(addr);
    if (ok && mounted) _emailController.clear();
  }

  Future<void> _syncEmail(String accountId) async {
    final body = _bodyController.text.trim();
    if (body.isEmpty) {
      setState(() => _bodyError = 'Please enter bank email content.');
      return;
    }
    setState(() => _bodyError = null);

    await ref
        .read(emailControllerProvider.notifier)
        .ingestSampleOrCustomMessage(
          accountId: accountId,
          providerMessageId: 'msg-${DateTime.now().millisecondsSinceEpoch}',
          sender: 'wondr@bni.co.id',
          subject: _subjectController.text.trim(),
          body: body,
        );
    if (mounted) {
      _bodyController.clear();
      _subjectController.clear();
      FocusScope.of(context).unfocus();
    }
  }

  @override
  Widget build(BuildContext context) {
    final emailState = ref.watch(emailControllerProvider);
    final isOwner =
        ref.watch(authControllerProvider).user?.activeMembership?.isOwner ??
            false;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Email Bank Ingestion'),
        actions: [
          TextButton.icon(
            key: const Key('email_open_drafts_button'),
            onPressed: () => context.push(AppRoutes.ocr),
            icon: const Icon(Icons.fact_check_outlined),
            label: const Text('Review Drafts'),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          children: [
            if (emailState.errorMessage != null) ...[
              Card(
                color: AppColors.error.withValues(alpha: 0.08),
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Text(
                    emailState.errorMessage!,
                    style: textTheme.bodyMedium?.copyWith(
                      color: AppColors.error,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
            ],
            if (isOwner)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Connect Gmail Account (wondr by BNI / BCA)',
                        style: textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      TextField(
                        key: const Key('connect_gmail_field'),
                        controller: _emailController,
                        keyboardType: TextInputType.emailAddress,
                        decoration: const InputDecoration(
                          labelText: 'Gmail Address',
                          hintText: 'ayah@gmail.com',
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      FilledButton.icon(
                        key: const Key('connect_gmail_button'),
                        onPressed: emailState.isLoading ? null : _connectGmail,
                        icon: const Icon(Icons.mail_outline),
                        label: const Text('Connect Account'),
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              'Connected Accounts (${emailState.accounts.length})',
              style: textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            ...emailState.accounts.map(
              (acc) => Card(
                child: ListTile(
                  leading: const CircleAvatar(child: Icon(Icons.email)),
                  title: Text(acc.emailAddress),
                  subtitle: Text(acc.provider.toUpperCase()),
                  trailing: isOwner
                      ? IconButton(
                          tooltip: 'Disconnect',
                          icon: const Icon(
                            Icons.link_off,
                            color: AppColors.error,
                          ),
                          onPressed: () async {
                            final ok = await showConfirmDialog(
                              context,
                              title: 'Disconnect Email Account',
                              message: 'Disconnect "${acc.emailAddress}"?',
                              confirmLabel: 'Disconnect',
                            );
                            if (ok) {
                              await ref
                                  .read(emailControllerProvider.notifier)
                                  .disconnectAccount(acc.id);
                            }
                          },
                        )
                      : null,
                ),
              ),
            ),
            if (emailState.accounts.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.lg),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Sync Bank Notification Email',
                        style: textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      TextField(
                        controller: _subjectController,
                        decoration: const InputDecoration(labelText: 'Subject'),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      TextField(
                        key: const Key('email_body_field'),
                        controller: _bodyController,
                        maxLines: 3,
                        onChanged: (_) {
                          if (_bodyError != null) {
                            setState(() => _bodyError = null);
                          }
                        },
                        decoration: InputDecoration(
                          labelText: 'Bank Email Content (wondr by BNI / BCA)',
                          hintText:
                              'Kamu baru aja top-up TapCash.\nTanggal 12 Des 2026\nTotal Rp40.000',
                          errorText: _bodyError,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      FilledButton.icon(
                        key: const Key('sync_email_button'),
                        onPressed: emailState.isSyncing
                            ? null
                            : () => _syncEmail(emailState.accounts.first.id),
                        icon: const Icon(Icons.sync),
                        label: Text(
                          emailState.isSyncing
                              ? 'Syncing...'
                              : 'Parse & Create Draft',
                        ),
                      ),
                      if (emailState.lastResult != null) ...[
                        const SizedBox(height: AppSpacing.md),
                        Text(
                          'Last Sync: ${emailState.lastResult!.parsedCount} parsed, '
                          '${emailState.lastResult!.ignoredCount} ignored, '
                          '${emailState.lastResult!.skippedDuplicates} duplicates',
                          key: const Key('email_sync_summary'),
                          style: textTheme.bodySmall?.copyWith(
                            color: AppColors.success,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.xl),
            Text(
              'Processed Messages (${emailState.messages.length})',
              style: textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            ...emailState.messages.map(
              (msg) => Card(
                child: ListTile(
                  title: Text(msg.subject),
                  subtitle: Text('${msg.sender} • ${msg.processingStatus.toUpperCase()}'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
