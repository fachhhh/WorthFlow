import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../authentication/presentation/auth_controller.dart';
import 'family_controller.dart';

class FamilyOverviewPage extends ConsumerStatefulWidget {
  const FamilyOverviewPage({super.key});

  @override
  ConsumerState<FamilyOverviewPage> createState() => _FamilyOverviewPageState();
}

class _FamilyOverviewPageState extends ConsumerState<FamilyOverviewPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(familyControllerProvider.notifier).loadWorkspace();
    });
  }

  Future<void> _showAddMemberDialog() async {
    final result = await showDialog<({String displayName, String role})>(
      context: context,
      builder: (_) => const _AddMemberDialog(),
    );

    if (result != null && result.displayName.isNotEmpty) {
      await ref.read(familyControllerProvider.notifier).addMember(
            displayName: result.displayName,
            role: result.role,
          );
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);
    final familyState = ref.watch(familyControllerProvider);
    final isOwner = authState.user?.activeMembership?.isOwner ?? false;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(familyState.family?.name ?? 'WorthFlow'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: () =>
                ref.read(familyControllerProvider.notifier).loadWorkspace(),
            icon: const Icon(Icons.refresh),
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
      floatingActionButton: isOwner
          ? FloatingActionButton.extended(
              key: const Key('add_member_fab'),
              onPressed: _showAddMemberDialog,
              icon: const Icon(Icons.person_add),
              label: const Text('Add Member'),
            )
          : null,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () =>
              ref.read(familyControllerProvider.notifier).loadWorkspace(),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.lg,
              AppSpacing.lg,
              96,
            ),
            children: [
              if (familyState.errorMessage != null) ...[
                Card(
                  color: AppColors.error.withValues(alpha: 0.08),
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Text(
                      familyState.errorMessage!,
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
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Active Workspace',
                        style: textTheme.labelLarge?.copyWith(
                          color: AppColors.gray500,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        familyState.family?.name ?? 'Loading...',
                        style: textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Wrap(
                        spacing: AppSpacing.sm,
                        children: [
                          Chip(
                            label: Text(
                              'Currency: ${familyState.family?.currencyCode ?? "-"}',
                            ),
                          ),
                          Chip(
                            label: Text(
                              'Role: ${authState.user?.activeMembership?.role ?? "-"}',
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
                'Family Members (${familyState.members.length})',
                style: textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              if (familyState.isLoading && familyState.members.isEmpty)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(AppSpacing.xl),
                    child: CircularProgressIndicator(),
                  ),
                )
              else
                ...familyState.members.map(
                  (member) => Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: Card(
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor:
                              AppColors.primary.withValues(alpha: 0.12),
                          foregroundColor: AppColors.primary,
                          child: Text(
                            member.displayName.isNotEmpty
                                ? member.displayName[0].toUpperCase()
                                : '?',
                          ),
                        ),
                        title: Text(member.displayName),
                        subtitle: Text(
                          '${member.role.toUpperCase()} • '
                          '${member.userId != null ? "Linked Account" : "Profile Only"}',
                        ),
                        trailing: isOwner && member.role != 'owner'
                            ? IconButton(
                                tooltip: 'Archive Member',
                                icon: const Icon(
                                  Icons.archive_outlined,
                                  color: AppColors.error,
                                ),
                                onPressed: () async {
                                  final ok = await showConfirmDialog(
                                    context,
                                    title: 'Archive Member',
                                    message:
                                        'Archive "${member.displayName}" from this family workspace?',
                                    confirmLabel: 'Archive',
                                  );
                                  if (ok) {
                                    await ref
                                        .read(familyControllerProvider.notifier)
                                        .archiveMember(member.id);
                                  }
                                },
                              )
                            : null,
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

class _AddMemberDialog extends StatefulWidget {
  const _AddMemberDialog();

  @override
  State<_AddMemberDialog> createState() => _AddMemberDialogState();
}

class _AddMemberDialogState extends State<_AddMemberDialog> {
  final _nameController = TextEditingController();
  String _selectedRole = 'parent';
  String? _nameError;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _submit() {
    final trimmed = _nameController.text.trim();
    if (trimmed.isEmpty) {
      setState(() => _nameError = 'Display name is required.');
      return;
    }
    Navigator.of(context).pop((displayName: trimmed, role: _selectedRole));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Add Family Member'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            key: const Key('add_member_name_field'),
            controller: _nameController,
            onChanged: (_) {
              if (_nameError != null) setState(() => _nameError = null);
            },
            decoration: InputDecoration(
              labelText: 'Display Name',
              hintText: 'Ibu / Adik',
              errorText: _nameError,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          DropdownButtonFormField<String>(
            initialValue: _selectedRole,
            decoration: const InputDecoration(labelText: 'Role'),
            items: const [
              DropdownMenuItem(value: 'parent', child: Text('Parent')),
              DropdownMenuItem(value: 'child', child: Text('Child')),
              DropdownMenuItem(value: 'viewer', child: Text('Viewer')),
            ],
            onChanged: (value) {
              if (value != null) {
                setState(() => _selectedRole = value);
              }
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
          key: const Key('confirm_add_member_button'),
          onPressed: _submit,
          child: const Text('Add'),
        ),
      ],
    );
  }
}
