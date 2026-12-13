import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_spacing.dart';
import 'transactions_controller.dart';

class AddTransactionPage extends ConsumerStatefulWidget {
  const AddTransactionPage({super.key});

  @override
  ConsumerState<AddTransactionPage> createState() => _AddTransactionPageState();
}

class _AddTransactionPageState extends ConsumerState<AddTransactionPage> {
  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  final _merchantController = TextEditingController();
  final _descriptionController = TextEditingController();
  String _transactionType = 'expense';
  String? _selectedCategoryId;
  bool _isSaving = false;

  @override
  void dispose() {
    _amountController.dispose();
    _merchantController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _isSaving = true);
    final amount = double.parse(_amountController.text.trim());
    final categories = ref
        .read(transactionsControllerProvider)
        .categories
        .where((c) => c.type == _transactionType)
        .toList();
    final categoryId = _selectedCategoryId ??
        (categories.isNotEmpty
            ? categories.first.id
            : 'offline-default-$_transactionType');

    await ref
        .read(transactionsControllerProvider.notifier)
        .addTransactionOffline(
          categoryId: categoryId,
          transactionType: _transactionType,
          amount: amount,
          transactionDate: DateTime.now(),
          merchant: _merchantController.text,
          description: _descriptionController.text,
        );

    if (mounted) {
      setState(() => _isSaving = false);
      context.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final txState = ref.watch(transactionsControllerProvider);
    final matchingCategories = txState.categories
        .where((c) => c.type == _transactionType)
        .toList();

    final effectiveCategoryId =
        matchingCategories.any((c) => c.id == _selectedCategoryId)
            ? _selectedCategoryId
            : (matchingCategories.isNotEmpty
                ? matchingCategories.first.id
                : null);

    return Scaffold(
      appBar: AppBar(title: const Text('Add Transaction')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SegmentedButton<String>(
                          key: const Key('tx_type_selector'),
                          segments: const [
                            ButtonSegment(
                              value: 'expense',
                              label: Text('Expense'),
                              icon: Icon(Icons.arrow_upward),
                            ),
                            ButtonSegment(
                              value: 'income',
                              label: Text('Income'),
                              icon: Icon(Icons.arrow_downward),
                            ),
                          ],
                          selected: {_transactionType},
                          onSelectionChanged: (selection) {
                            setState(() {
                              _transactionType = selection.first;
                              _selectedCategoryId = null;
                            });
                          },
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        TextFormField(
                          key: const Key('tx_amount_field'),
                          controller: _amountController,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: const InputDecoration(
                            labelText: 'Amount (IDR)',
                            hintText: '50000',
                          ),
                          validator: (value) {
                            final parsed = double.tryParse(value?.trim() ?? '');
                            if (parsed == null || parsed <= 0) {
                              return 'Amount must be greater than zero.';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        if (matchingCategories.isNotEmpty) ...[
                          DropdownButtonFormField<String>(
                            key: ValueKey(
                              'cat_${_transactionType}_$effectiveCategoryId',
                            ),
                            initialValue: effectiveCategoryId,
                            decoration: const InputDecoration(
                              labelText: 'Category',
                            ),
                            items: matchingCategories
                                .map(
                                  (c) => DropdownMenuItem(
                                    value: c.id,
                                    child: Text(c.name),
                                  ),
                                )
                                .toList(),
                            onChanged: (value) {
                              setState(() => _selectedCategoryId = value);
                            },
                          ),
                          const SizedBox(height: AppSpacing.lg),
                        ],
                        TextFormField(
                          key: const Key('tx_merchant_field'),
                          controller: _merchantController,
                          decoration: const InputDecoration(
                            labelText: 'Merchant (Optional)',
                            hintText: 'Warung Padang',
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        TextFormField(
                          key: const Key('tx_description_field'),
                          controller: _descriptionController,
                          maxLines: 2,
                          decoration: const InputDecoration(
                            labelText: 'Notes (Optional)',
                            hintText: 'Family lunch',
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xl),
                        FilledButton(
                          key: const Key('save_tx_button'),
                          onPressed: _isSaving ? null : _submit,
                          child: _isSaving
                              ? const SizedBox(
                                  height: 20,
                                  width: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Text('Save Transaction'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
