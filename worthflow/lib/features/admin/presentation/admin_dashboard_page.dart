import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import 'admin_controller.dart';

class AdminDashboardPage extends ConsumerStatefulWidget {
  const AdminDashboardPage({super.key});

  @override
  ConsumerState<AdminDashboardPage> createState() => _AdminDashboardPageState();
}

class _AdminDashboardPageState extends ConsumerState<AdminDashboardPage> {
  final _sheetIdController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(adminControllerProvider.notifier).loadOverview();
    });
  }

  @override
  void dispose() {
    _sheetIdController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final adminState = ref.watch(adminControllerProvider);
    final ov = adminState.overview;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Admin & Export Console'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: () =>
                ref.read(adminControllerProvider.notifier).loadOverview(),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          children: [
            if (adminState.errorMessage != null) ...[
              Card(
                color: AppColors.error.withValues(alpha: 0.08),
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Text(
                    adminState.errorMessage!,
                    style: textTheme.bodyMedium?.copyWith(
                      color: AppColors.error,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
            ],
            if (adminState.statusMessage != null) ...[
              Card(
                color: AppColors.success.withValues(alpha: 0.08),
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Text(
                    adminState.statusMessage!,
                    key: const Key('admin_status_message'),
                    style: textTheme.bodyMedium?.copyWith(
                      color: AppColors.success,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
            ],
            Text(
              'System Monitoring',
              style: textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                _StatChip(label: 'Members', value: '${ov.activeMembers}'),
                _StatChip(
                  label: 'Transactions',
                  value: '${ov.activeTransactions}',
                ),
                _StatChip(label: 'Assets', value: '${ov.activeAssets}'),
                _StatChip(
                  label: 'Pending Drafts',
                  value: '${ov.pendingDrafts}',
                ),
                _StatChip(
                  label: 'Email Accounts',
                  value: '${ov.connectedEmailAccounts}',
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xl),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Export & Google Sheets Sync',
                      style: textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            key: const Key('export_csv_button'),
                            onPressed: adminState.isLoading
                                ? null
                                : () => ref
                                    .read(adminControllerProvider.notifier)
                                    .exportCsv(),
                            icon: const Icon(Icons.table_view_outlined),
                            label: const Text('Export CSV'),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: OutlinedButton.icon(
                            key: const Key('export_xlsx_button'),
                            onPressed: adminState.isLoading
                                ? null
                                : () => ref
                                    .read(adminControllerProvider.notifier)
                                    .exportExcel(),
                            icon: const Icon(Icons.grid_on_outlined),
                            label: const Text('Export Excel'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    TextField(
                      key: const Key('sheets_id_field'),
                      controller: _sheetIdController,
                      decoration: const InputDecoration(
                        labelText: 'Google Spreadsheet ID',
                        hintText: '1BxiMVs0XRA5nFMdKvBdBZjgmUUqptlbs74OgvE2upms',
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    FilledButton.icon(
                      key: const Key('sync_sheets_button'),
                      onPressed: adminState.isLoading
                          ? null
                          : () {
                              final id = _sheetIdController.text.trim();
                              if (id.isNotEmpty) {
                                ref
                                    .read(adminControllerProvider.notifier)
                                    .syncSheets(id);
                              }
                            },
                      icon: const Icon(Icons.cloud_sync_outlined),
                      label: const Text('Sync to Google Sheets'),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            Text(
              'Recent Audit Logs (${ov.recentAuditLogs.length})',
              style: textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            ...ov.recentAuditLogs.map(
              (log) => Card(
                child: ListTile(
                  leading: const Icon(
                    Icons.history_outlined,
                    color: AppColors.primary,
                  ),
                  title: Text(log.action),
                  subtitle: Text(
                    '${log.entityType} • '
                    '${DateFormat('dd MMM yyyy HH:mm').format(log.createdAt.toLocal())}',
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatChip extends StatelessWidget {
  const _StatChip({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Semantics(
      readOnly: true,
      label: '$label: $value',
      child: ExcludeSemantics(
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(AppSpacing.sm),
            border: Border.all(
              color: AppColors.primary.withValues(alpha: 0.25),
            ),
          ),
          child: Text(
            '$label: $value',
            style: textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}
