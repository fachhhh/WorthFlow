import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../authentication/presentation/auth_controller.dart';
import 'categories_controller.dart';

class CategoriesPage extends ConsumerStatefulWidget {
  const CategoriesPage({super.key});

  @override
  ConsumerState<CategoriesPage> createState() => _CategoriesPageState();
}

class _CategoriesPageState extends ConsumerState<CategoriesPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(categoriesControllerProvider.notifier).loadCategories();
    });
  }

  Future<void> _showAddCategoryDialog() async {
    final result = await showDialog<({String name, String type})>(
      context: context,
      builder: (_) => const _AddCategoryDialog(),
    );
    if (result != null && result.name.isNotEmpty) {
      await ref.read(categoriesControllerProvider.notifier).createCategory(
            name: result.name,
            type: result.type,
          );
    }
  }

  @override
  Widget build(BuildContext context) {
    final catState = ref.watch(categoriesControllerProvider);
    final role =
        ref.watch(authControllerProvider).user?.activeMembership?.role ?? '';
    final canEdit = role == 'owner' || role == 'parent';
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Categories'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: () =>
                ref.read(categoriesControllerProvider.notifier).loadCategories(),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      floatingActionButton: canEdit
          ? FloatingActionButton.extended(
              key: const Key('add_category_fab'),
              onPressed: _showAddCategoryDialog,
              icon: const Icon(Icons.add),
              label: const Text('Add Category'),
            )
          : null,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.lg,
            AppSpacing.lg,
            96,
          ),
          children: [
            if (catState.errorMessage != null) ...[
              Card(
                color: AppColors.error.withValues(alpha: 0.08),
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Text(
                    catState.errorMessage!,
                    style: textTheme.bodyMedium?.copyWith(
                      color: AppColors.error,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
            ],
            Text(
              'Active Categories (${catState.categories.length})',
              style: textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            if (catState.categories.isEmpty && !catState.isLoading)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  child: Text(
                    'No categories yet. Tap Add Category to create Food, Transport, Salary, etc.',
                    textAlign: TextAlign.center,
                    style: textTheme.bodyMedium?.copyWith(
                      color: AppColors.gray500,
                    ),
                  ),
                ),
              )
            else
              ...catState.categories.map((cat) {
                final isIncome = cat.type == 'income';
                final badgeColor = isIncome
                    ? AppColors.success
                    : cat.type == 'expense'
                        ? AppColors.error
                        : AppColors.info;
                return Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: Card(
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: badgeColor.withValues(alpha: 0.12),
                        foregroundColor: badgeColor,
                        child: Icon(
                          isIncome
                              ? Icons.arrow_downward
                              : Icons.category_outlined,
                        ),
                      ),
                      title: Text(cat.name),
                      subtitle: Text(cat.type.toUpperCase()),
                      trailing: canEdit
                          ? IconButton(
                              tooltip: 'Archive Category',
                              icon: const Icon(
                                Icons.archive_outlined,
                                color: AppColors.error,
                              ),
                              onPressed: () async {
                                final ok = await showConfirmDialog(
                                  context,
                                  title: 'Archive Category',
                                  message: 'Archive category "${cat.name}"?',
                                  confirmLabel: 'Archive',
                                );
                                if (ok) {
                                  await ref
                                      .read(
                                        categoriesControllerProvider.notifier,
                                      )
                                      .archiveCategory(cat.id);
                                }
                              },
                            )
                          : null,
                    ),
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}

class _AddCategoryDialog extends StatefulWidget {
  const _AddCategoryDialog();

  @override
  State<_AddCategoryDialog> createState() => _AddCategoryDialogState();
}

class _AddCategoryDialogState extends State<_AddCategoryDialog> {
  final _nameController = TextEditingController();
  String _selectedType = 'expense';
  String? _nameError;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _submit() {
    final trimmed = _nameController.text.trim();
    if (trimmed.isEmpty) {
      setState(() => _nameError = 'Category name is required.');
      return;
    }
    Navigator.of(context).pop((name: trimmed, type: _selectedType));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Add Category'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            key: const Key('category_name_field'),
            controller: _nameController,
            onChanged: (_) {
              if (_nameError != null) setState(() => _nameError = null);
            },
            decoration: InputDecoration(
              labelText: 'Category Name',
              hintText: 'Food / Transport / Salary',
              errorText: _nameError,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          DropdownButtonFormField<String>(
            key: const Key('category_type_dropdown'),
            initialValue: _selectedType,
            decoration: const InputDecoration(labelText: 'Type'),
            items: const [
              DropdownMenuItem(value: 'expense', child: Text('EXPENSE')),
              DropdownMenuItem(value: 'income', child: Text('INCOME')),
              DropdownMenuItem(value: 'transfer', child: Text('TRANSFER')),
              DropdownMenuItem(value: 'adjustment', child: Text('ADJUSTMENT')),
            ],
            onChanged: (value) {
              if (value != null) setState(() => _selectedType = value);
            },
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('confirm_add_category_button'),
          onPressed: _submit,
          child: const Text('Save'),
        ),
      ],
    );
  }
}
