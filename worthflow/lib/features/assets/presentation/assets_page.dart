import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../authentication/presentation/auth_controller.dart';
import '../domain/asset_models.dart';
import 'assets_controller.dart';

class AssetsPage extends ConsumerStatefulWidget {
  const AssetsPage({super.key});

  @override
  ConsumerState<AssetsPage> createState() => _AssetsPageState();
}

class _AssetsPageState extends ConsumerState<AssetsPage> {
  final _currencyFormat = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(assetsControllerProvider.notifier).loadAssets();
    });
  }

  Future<void> _showAddAssetDialog() async {
    final result = await showDialog<
        ({String name, String type, double balance, String institution})>(
      context: context,
      builder: (_) => const _AddAssetDialog(),
    );
    if (result != null) {
      await ref.read(assetsControllerProvider.notifier).createAsset(
            name: result.name,
            assetType: result.type,
            initialBalance: result.balance,
            institution: result.institution,
          );
    }
  }

  Future<void> _showValuationDialog(AssetItem asset) async {
    final result = await showDialog<({double amount, String notes})>(
      context: context,
      builder: (_) => _AddValuationDialog(asset: asset),
    );
    if (result != null) {
      await ref.read(assetsControllerProvider.notifier).updateValuation(
            assetId: asset.id,
            valuationAmount: result.amount,
            notes: result.notes,
          );
    }
  }

  @override
  Widget build(BuildContext context) {
    final assetsState = ref.watch(assetsControllerProvider);
    final role =
        ref.watch(authControllerProvider).user?.activeMembership?.role ?? '';
    final canEdit = role == 'owner' || role == 'parent';
    final isOwner = role == 'owner';
    final summary = assetsState.summary;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Family Assets & Net Worth'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: () =>
                ref.read(assetsControllerProvider.notifier).loadAssets(),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      floatingActionButton: canEdit
          ? FloatingActionButton.extended(
              key: const Key('add_asset_fab'),
              onPressed: _showAddAssetDialog,
              icon: const Icon(Icons.add),
              label: const Text('Add Asset'),
            )
          : null,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () =>
              ref.read(assetsControllerProvider.notifier).loadAssets(),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.lg,
              AppSpacing.lg,
              96,
            ),
            children: [
              if (assetsState.errorMessage != null) ...[
                Card(
                  color: AppColors.error.withValues(alpha: 0.08),
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Text(
                      assetsState.errorMessage!,
                      style: textTheme.bodyMedium?.copyWith(
                        color: AppColors.error,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
              ],
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Family Net Worth',
                        style: textTheme.labelLarge?.copyWith(
                          color: AppColors.gray500,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        _currencyFormat.format(summary.netWorth),
                        key: const Key('assets_page_net_worth'),
                        style: textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: summary.netWorth >= 0
                              ? AppColors.primary
                              : AppColors.error,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Assets: ${_currencyFormat.format(summary.totalAssets)}',
                              style: textTheme.bodyMedium?.copyWith(
                                color: AppColors.success,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          Expanded(
                            child: Text(
                              'Loans: ${_currencyFormat.format(summary.totalLiabilities)}',
                              style: textTheme.bodyMedium?.copyWith(
                                color: AppColors.error,
                                fontWeight: FontWeight.w600,
                              ),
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
                'Tracked Accounts & Assets (${assetsState.assets.length})',
                style: textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              if (assetsState.assets.isEmpty && !assetsState.isLoading)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.xl),
                    child: Text(
                      'No assets tracked yet. Tap Add Asset to record bank accounts, cash, gold, stocks, property, or loans.',
                      textAlign: TextAlign.center,
                      style: textTheme.bodyMedium?.copyWith(
                        color: AppColors.gray500,
                      ),
                    ),
                  ),
                )
              else
                ...assetsState.assets.map(
                  (asset) => Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: Card(
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: (asset.isLiability
                                  ? AppColors.error
                                  : AppColors.primary)
                              .withValues(alpha: 0.12),
                          foregroundColor: asset.isLiability
                              ? AppColors.error
                              : AppColors.primary,
                          child: Icon(
                            asset.isLiability
                                ? Icons.credit_card_off_outlined
                                : Icons.account_balance_wallet_outlined,
                          ),
                        ),
                        title: Text(asset.name),
                        subtitle: Text(
                          '${asset.assetType.toUpperCase()}'
                          '${asset.institution != null ? " • ${asset.institution}" : ""}',
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _currencyFormat.format(asset.currentBalance),
                              style: textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: asset.isLiability
                                    ? AppColors.error
                                    : Theme.of(context).colorScheme.onSurface,
                              ),
                            ),
                            if (canEdit)
                              IconButton(
                                tooltip: 'Update Valuation',
                                icon: const Icon(Icons.edit_outlined, size: 20),
                                onPressed: () => _showValuationDialog(asset),
                              ),
                            if (isOwner)
                              IconButton(
                                tooltip: 'Archive Asset',
                                icon: const Icon(
                                  Icons.archive_outlined,
                                  size: 20,
                                  color: AppColors.error,
                                ),
                                onPressed: () async {
                                  final ok = await showConfirmDialog(
                                    context,
                                    title: 'Archive Asset',
                                    message: 'Archive "${asset.name}"?',
                                    confirmLabel: 'Archive',
                                  );
                                  if (ok) {
                                    await ref
                                        .read(assetsControllerProvider.notifier)
                                        .archiveAsset(asset.id);
                                  }
                                },
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AddAssetDialog extends StatefulWidget {
  const _AddAssetDialog();

  @override
  State<_AddAssetDialog> createState() => _AddAssetDialogState();
}

class _AddAssetDialogState extends State<_AddAssetDialog> {
  final _nameController = TextEditingController();
  final _balanceController = TextEditingController();
  final _institutionController = TextEditingController();
  String _selectedType = 'bank';
  String? _nameError;
  String? _balanceError;

  @override
  void dispose() {
    _nameController.dispose();
    _balanceController.dispose();
    _institutionController.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _nameController.text.trim();
    final balance = double.tryParse(_balanceController.text.trim());
    setState(() {
      _nameError = name.isEmpty ? 'Asset name is required.' : null;
      _balanceError = (balance == null || balance < 0)
          ? 'Enter a valid non-negative amount.'
          : null;
    });
    if (_nameError != null || _balanceError != null) return;
    Navigator.of(context).pop((
      name: name,
      type: _selectedType,
      balance: balance!,
      institution: _institutionController.text.trim(),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Add Asset'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              key: const Key('asset_name_field'),
              controller: _nameController,
              onChanged: (_) {
                if (_nameError != null) setState(() => _nameError = null);
              },
              decoration: InputDecoration(
                labelText: 'Asset Name',
                hintText: 'BCA Tabungan / Rumah / Emas',
                errorText: _nameError,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            DropdownButtonFormField<String>(
              key: const Key('asset_type_dropdown'),
              initialValue: _selectedType,
              decoration: const InputDecoration(labelText: 'Asset Type'),
              items: supportedAssetTypes
                  .map(
                    (t) => DropdownMenuItem(
                      value: t,
                      child: Text(t.toUpperCase()),
                    ),
                  )
                  .toList(),
              onChanged: (value) {
                if (value != null) setState(() => _selectedType = value);
              },
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              key: const Key('asset_balance_field'),
              controller: _balanceController,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              onChanged: (_) {
                if (_balanceError != null) setState(() => _balanceError = null);
              },
              decoration: InputDecoration(
                labelText: 'Balance (IDR)',
                hintText: '10000000',
                errorText: _balanceError,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              key: const Key('asset_institution_field'),
              controller: _institutionController,
              decoration: const InputDecoration(
                labelText: 'Institution (Optional)',
                hintText: 'BCA / BNI / Antam',
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('confirm_add_asset_button'),
          onPressed: _submit,
          child: const Text('Save'),
        ),
      ],
    );
  }
}

class _AddValuationDialog extends StatefulWidget {
  const _AddValuationDialog({required this.asset});

  final AssetItem asset;

  @override
  State<_AddValuationDialog> createState() => _AddValuationDialogState();
}

class _AddValuationDialogState extends State<_AddValuationDialog> {
  late final TextEditingController _amountController;
  final _notesController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _amountController = TextEditingController(
      text: widget.asset.currentBalance.toStringAsFixed(0),
    );
  }

  @override
  void dispose() {
    _amountController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Update Valuation: ${widget.asset.name}'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _amountController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'New Valuation (IDR)'),
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: _notesController,
            decoration: const InputDecoration(labelText: 'Notes (Optional)'),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            final amount = double.tryParse(_amountController.text.trim()) ?? -1;
            if (amount < 0) return;
            Navigator.of(context).pop((
              amount: amount,
              notes: _notesController.text.trim(),
            ));
          },
          child: const Text('Update'),
        ),
      ],
    );
  }
}
