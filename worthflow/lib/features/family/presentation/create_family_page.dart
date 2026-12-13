import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../authentication/presentation/auth_controller.dart';
import 'family_controller.dart';

class CreateFamilyPage extends ConsumerStatefulWidget {
  const CreateFamilyPage({super.key});

  @override
  ConsumerState<CreateFamilyPage> createState() => _CreateFamilyPageState();
}

class _CreateFamilyPageState extends ConsumerState<CreateFamilyPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _displayNameController = TextEditingController();
  String _currencyCode = 'IDR';

  @override
  void dispose() {
    _nameController.dispose();
    _displayNameController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    await ref.read(familyControllerProvider.notifier).createFamily(
          name: _nameController.text,
          currencyCode: _currencyCode,
          ownerDisplayName: _displayNameController.text,
        );
  }

  @override
  Widget build(BuildContext context) {
    final familyState = ref.watch(familyControllerProvider);
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Create Family Workspace'),
        actions: [
          IconButton(
            tooltip: 'Sign Out',
            onPressed: () =>
                ref.read(authControllerProvider.notifier).logout(),
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Set up your family',
                          style: textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          'Create a shared workspace to track family transactions and assets.',
                          style: textTheme.bodyMedium?.copyWith(
                            color: AppColors.gray500,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xl),
                        if (familyState.errorMessage != null) ...[
                          Text(
                            familyState.errorMessage!,
                            style: textTheme.bodySmall?.copyWith(
                              color: AppColors.error,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.lg),
                        ],
                        TextFormField(
                          key: const Key('family_name_field'),
                          controller: _nameController,
                          decoration: const InputDecoration(
                            labelText: 'Family Name',
                            hintText: 'Keluarga Fachri',
                          ),
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Family name is required.';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        TextFormField(
                          key: const Key('owner_display_name_field'),
                          controller: _displayNameController,
                          decoration: const InputDecoration(
                            labelText: 'Your Display Name',
                            hintText: 'Ayah / Ibu',
                          ),
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Display name is required.';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        DropdownButtonFormField<String>(
                          key: const Key('currency_dropdown'),
                          initialValue: _currencyCode,
                          decoration: const InputDecoration(
                            labelText: 'Primary Currency',
                          ),
                          items: const [
                            DropdownMenuItem(value: 'IDR', child: Text('IDR')),
                            DropdownMenuItem(value: 'USD', child: Text('USD')),
                            DropdownMenuItem(value: 'SGD', child: Text('SGD')),
                          ],
                          onChanged: (value) {
                            if (value != null) {
                              setState(() => _currencyCode = value);
                            }
                          },
                        ),
                        const SizedBox(height: AppSpacing.xl),
                        FilledButton(
                          key: const Key('create_family_submit_button'),
                          onPressed: familyState.isLoading ? null : _submit,
                          child: familyState.isLoading
                              ? const SizedBox(
                                  height: 20,
                                  width: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Text('Create Workspace'),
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
