import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../assets/presentation/assets_controller.dart';
import '../../authentication/presentation/auth_controller.dart';
import '../../sync/domain/sync_models.dart';
import '../../sync/presentation/sync_controller.dart';
import '../../transactions/presentation/transactions_controller.dart';

class DashboardPage extends ConsumerStatefulWidget {
  const DashboardPage({super.key});

  @override
  ConsumerState<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends ConsumerState<DashboardPage> {
  final _currencyFormat = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref
          .read(transactionsControllerProvider.notifier)
          .loadLocal(triggerSync: true);
      ref.read(assetsControllerProvider.notifier).loadAssets();
    });
  }

  Color _syncBadgeColor(SyncSummary sync) {
    if (sync.isSyncing) return AppColors.info;
    if (sync.failedCount > 0) return AppColors.error;
    if (sync.pendingCount > 0) return AppColors.warning;
    return AppColors.success;
  }

  Color _txStatusColor(EntitySyncStatus status) => switch (status) {
        EntitySyncStatus.synced => AppColors.success,
        EntitySyncStatus.pending => AppColors.warning,
        EntitySyncStatus.syncing => AppColors.info,
        EntitySyncStatus.failed => AppColors.error,
      };

  @override
  Widget build(BuildContext context) {
    final txState = ref.watch(transactionsControllerProvider);
    final assetsState = ref.watch(assetsControllerProvider);
    final syncSummary = ref.watch(syncControllerProvider);
    final isOwner =
        ref.watch(authControllerProvider).user?.activeMembership?.isOwner ??
            false;
    final summary = txState.summary;
    final assetSummary = assetsState.summary;
    final textTheme = Theme.of(context).textTheme;
    final syncColor = _syncBadgeColor(syncSummary);

    return Scaffold(
      appBar: AppBar(
        title: const Text('WorthFlow Dashboard'),
        actions: [
          if (isOwner)
            IconButton(
              key: const Key('open_admin_button'),
              tooltip: 'Admin & Export',
              onPressed: () => context.push(AppRoutes.admin),
              icon: const Icon(Icons.admin_panel_settings_outlined),
            ),
          IconButton(
            key: const Key('open_email_button'),
            tooltip: 'Email Bank Ingestion',
            onPressed: () => context.push(AppRoutes.email),
            icon: const Icon(Icons.mail_outline),
          ),
          IconButton(
            key: const Key('open_ocr_button'),
            tooltip: 'Receipt OCR & Drafts',
            onPressed: () => context.push(AppRoutes.ocr),
            icon: const Icon(Icons.document_scanner_outlined),
          ),
          IconButton(
            key: const Key('open_categories_button'),
            tooltip: 'Categories',
            onPressed: () => context.push(AppRoutes.categories),
            icon: const Icon(Icons.category_outlined),
          ),
          IconButton(
            key: const Key('open_assets_button'),
            tooltip: 'Assets & Net Worth',
            onPressed: () => context.push(AppRoutes.assets),
            icon: const Icon(Icons.account_balance_wallet_outlined),
          ),
          IconButton(
            key: const Key('open_family_button'),
            tooltip: 'Family Workspace',
            onPressed: () => context.push(AppRoutes.family),
            icon: const Icon(Icons.group_outlined),
          ),
          IconButton(
            key: const Key('logout_button'),
            tooltip: 'Sign Out',
            onPressed: () =>
                ref.read(authControllerProvider.notifier).logout(),
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('add_transaction_fab'),
        onPressed: () => context.push(AppRoutes.addTransaction),
        icon: const Icon(Icons.add),
        label: const Text('Add Transaction'),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () =>
              ref.read(transactionsControllerProvider.notifier).syncAndReload(),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.lg,
              AppSpacing.lg,
              96,
            ),
            children: [
              // Sync Transparency Banner
              InkWell(
                key: const Key('sync_status_banner'),
                borderRadius: BorderRadius.circular(AppSpacing.md),
                onTap: () => ref
                    .read(transactionsControllerProvider.notifier)
                    .syncAndReload(),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                    vertical: AppSpacing.md,
                  ),
                  decoration: BoxDecoration(
                    color: syncColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(AppSpacing.md),
                    border: Border.all(
                      color: syncColor.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        syncSummary.isSyncing
                            ? Icons.sync
                            : syncSummary.failedCount > 0
                                ? Icons.sync_problem
                                : syncSummary.pendingCount > 0
                                    ? Icons.cloud_upload_outlined
                                    : Icons.cloud_done_outlined,
                        color: syncColor,
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Text(
                          'Sync Status: ${syncSummary.displayLabel}',
                          style: textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                            color: syncColor,
                          ),
                        ),
                      ),
                      Text(
                        'Tap to sync',
                        style: textTheme.labelSmall?.copyWith(color: syncColor),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),

              // Dashboard V2: Net Worth & Asset Summary Card
              Card(
                child: InkWell(
                  key: const Key('net_worth_card'),
                  borderRadius: BorderRadius.circular(AppSpacing.lg),
                  onTap: () => context.push(AppRoutes.assets),
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.xl),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Net Worth',
                              style: textTheme.labelLarge?.copyWith(
                                color: AppColors.gray500,
                              ),
                            ),
                            Text(
                              '${assetSummary.assetCount} '
                              '${assetSummary.assetCount == 1 ? "account" : "accounts"} ›',
                              style: textTheme.labelMedium?.copyWith(
                                color: AppColors.primary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          _currencyFormat.format(assetSummary.netWorth),
                          key: const Key('dashboard_net_worth_value'),
                          style: textTheme.headlineMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: assetSummary.netWorth >= 0
                                ? AppColors.primary
                                : AppColors.error,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Text(
                          'Assets ${_currencyFormat.format(assetSummary.totalAssets)} • '
                          'Loans ${_currencyFormat.format(assetSummary.totalLiabilities)}',
                          style: textTheme.bodySmall?.copyWith(
                            color: AppColors.gray500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),

              // Net Cash Flow & Income/Expense Overview
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Net Cash Flow',
                        style: textTheme.labelLarge?.copyWith(
                          color: AppColors.gray500,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        _currencyFormat.format(summary.netCashFlow),
                        key: const Key('net_cash_flow_value'),
                        style: textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: summary.netCashFlow >= 0
                              ? Theme.of(context).colorScheme.onSurface
                              : AppColors.error,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      Row(
                        children: [
                          Expanded(
                            child: _SummaryMetricTile(
                              label: 'Total Income',
                              value: _currencyFormat.format(
                                summary.totalIncome,
                              ),
                              color: AppColors.success,
                              valueKey: const Key('total_income_value'),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: _SummaryMetricTile(
                              label: 'Total Expense',
                              value: _currencyFormat.format(
                                summary.totalExpense,
                              ),
                              color: AppColors.error,
                              valueKey: const Key('total_expense_value'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.xl),

              Text(
                'Recent Transactions (${summary.recentTransactions.length})',
                style: textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: AppSpacing.md),

              if (summary.recentTransactions.isEmpty)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.xl),
                    child: Column(
                      children: [
                        const Icon(
                          Icons.receipt_long_outlined,
                          size: 40,
                          color: AppColors.gray500,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Text(
                          'No transactions yet',
                          style: textTheme.titleSmall,
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          'Tap Add Transaction to record income or expenses — works offline too.',
                          textAlign: TextAlign.center,
                          style: textTheme.bodySmall?.copyWith(
                            color: AppColors.gray500,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              else
                ...summary.recentTransactions.map((tx) {
                  final isIncome = tx.transactionType == 'income';
                  final statusColor = _txStatusColor(tx.syncStatus);
                  return Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: Card(
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: (isIncome
                                  ? AppColors.success
                                  : AppColors.error)
                              .withValues(alpha: 0.12),
                          foregroundColor:
                              isIncome ? AppColors.success : AppColors.error,
                          child: Icon(
                            isIncome
                                ? Icons.arrow_downward
                                : Icons.arrow_upward,
                          ),
                        ),
                        title: Text(
                          tx.merchant ?? tx.description ?? tx.transactionType,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(
                          '${DateFormat('dd MMM yyyy').format(tx.transactionDate.toLocal())} • '
                          '${tx.syncStatus.wireValue.toUpperCase()}',
                          style: textTheme.bodySmall?.copyWith(
                            color: statusColor,
                          ),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '${isIncome ? "+" : "-"}${_currencyFormat.format(tx.amount)}',
                              style: textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: isIncome
                                    ? AppColors.success
                                    : AppColors.error,
                              ),
                            ),
                            IconButton(
                              tooltip: 'Delete Transaction',
                              icon: const Icon(
                                Icons.delete_outline,
                                size: 20,
                                color: AppColors.gray500,
                              ),
                              onPressed: () async {
                                final ok = await showConfirmDialog(
                                  context,
                                  title: 'Delete Transaction',
                                  message:
                                      'Remove "${tx.merchant ?? tx.description ?? tx.transactionType}"?',
                                  confirmLabel: 'Delete',
                                );
                                if (ok) {
                                  await ref
                                      .read(
                                        transactionsControllerProvider.notifier,
                                      )
                                      .deleteTransactionOffline(tx);
                                }
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
            ],
          ),
        ),
      ),
    );
  }
}

class _SummaryMetricTile extends StatelessWidget {
  const _SummaryMetricTile({
    required this.label,
    required this.value,
    required this.color,
    required this.valueKey,
  });

  final String label;
  final String value;
  final Color color;
  final Key valueKey;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppSpacing.md),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: textTheme.labelMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            value,
            key: valueKey,
            style: textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
