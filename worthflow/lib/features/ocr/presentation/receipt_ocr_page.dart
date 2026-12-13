import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../authentication/presentation/auth_controller.dart';
import '../../transactions/domain/transaction_models.dart';
import '../../transactions/presentation/transactions_controller.dart';
import '../domain/ocr_models.dart';
import 'ocr_controller.dart';

class ReceiptOcrPage extends ConsumerStatefulWidget {
  const ReceiptOcrPage({super.key});

  @override
  ConsumerState<ReceiptOcrPage> createState() => _ReceiptOcrPageState();
}

class _ReceiptOcrPageState extends ConsumerState<ReceiptOcrPage> {
  final _imageUrlController = TextEditingController(
    text: 'local://receipt-scan.jpg',
  );
  final _rawTextController = TextEditingController();
  String? _rawTextError;
  final _currencyFormat = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(ocrControllerProvider.notifier).loadDrafts();
    });
  }

  @override
  void dispose() {
    _imageUrlController.dispose();
    _rawTextController.dispose();
    super.dispose();
  }

  Future<void> _runExtraction() async {
    final imageUrl = _imageUrlController.text.trim();
    final rawText = _rawTextController.text.trim();
    if (imageUrl.isEmpty || rawText.isEmpty) {
      setState(
        () => _rawTextError = 'Please enter receipt text before extracting.',
      );
      return;
    }
    setState(() => _rawTextError = null);

    final draft = await ref.read(ocrControllerProvider.notifier).extractReceipt(
          imageUrl: imageUrl,
          rawText: rawText,
        );
    if (draft != null && mounted) {
      _rawTextController.clear();
      FocusScope.of(context).unfocus();
    }
  }

  Future<void> _showReviewDialog(TransactionDraftItem draft) async {
    final categories = ref.read(transactionsControllerProvider).categories;
    final result = await showDialog<
        ({String merchant, double amount, String categoryId, String notes})>(
      context: context,
      builder: (_) => _ReviewDraftDialog(
        draft: draft,
        categories: categories,
      ),
    );
    if (result != null) {
      final ok = await ref.read(ocrControllerProvider.notifier).approveDraft(
            draftId: draft.id,
            categoryId: result.categoryId,
            merchant: result.merchant,
            amount: result.amount,
            description: result.notes,
          );
      if (ok && mounted) {
        await ref
            .read(transactionsControllerProvider.notifier)
            .syncAndReload();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final ocrState = ref.watch(ocrControllerProvider);
    final role =
        ref.watch(authControllerProvider).user?.activeMembership?.role ?? '';
    final canReview = role == 'owner' || role == 'parent';
    final pending = ocrState.pendingDrafts;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Receipt OCR & Drafts'),
        actions: [
          IconButton(
            tooltip: 'Refresh Drafts',
            onPressed: () =>
                ref.read(ocrControllerProvider.notifier).loadDrafts(),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          children: [
            if (ocrState.errorMessage != null) ...[
              Card(
                color: AppColors.error.withValues(alpha: 0.08),
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Text(
                    ocrState.errorMessage!,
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
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Extract Receipt',
                      style: textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Paste OCR text or receipt scan details to generate a reviewable transaction draft.',
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.gray500,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    TextField(
                      key: const Key('ocr_image_url_field'),
                      controller: _imageUrlController,
                      decoration: const InputDecoration(
                        labelText: 'Receipt Image Reference / URL',
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    TextField(
                      key: const Key('ocr_raw_text_field'),
                      controller: _rawTextController,
                      maxLines: 4,
                      onChanged: (_) {
                        if (_rawTextError != null) {
                          setState(() => _rawTextError = null);
                        }
                      },
                      decoration: InputDecoration(
                        labelText: 'Receipt Text (OCR)',
                        hintText: 'INDOMARET\nTOTAL Rp 37.500',
                        errorText: _rawTextError,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    FilledButton.icon(
                      key: const Key('extract_receipt_button'),
                      onPressed: ocrState.isExtracting ? null : _runExtraction,
                      icon: const Icon(Icons.document_scanner_outlined),
                      label: Text(
                        ocrState.isExtracting
                            ? 'Extracting...'
                            : 'Extract to Draft',
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            Text(
              'Pending Review Drafts (${pending.length})',
              style: textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            if (pending.isEmpty && !ocrState.isLoading)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  child: Text(
                    'No pending drafts. Extracted receipts and email candidates will appear here for human verification.',
                    textAlign: TextAlign.center,
                    style: textTheme.bodyMedium?.copyWith(
                      color: AppColors.gray500,
                    ),
                  ),
                ),
              )
            else
              ...pending.map(
                (draft) => Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: Card(
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor:
                            AppColors.warning.withValues(alpha: 0.14),
                        foregroundColor: AppColors.warning,
                        child: Icon(
                          draft.sourceType == 'email'
                              ? Icons.mail_outline
                              : Icons.receipt_outlined,
                        ),
                      ),
                      title: Text(draft.merchant ?? 'Unknown Merchant'),
                      subtitle: Text(
                        '${draft.sourceType.toUpperCase()} • '
                        '${_currencyFormat.format(draft.amount)}',
                      ),
                      trailing: canReview
                          ? Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                TextButton(
                                  key: Key('review_draft_${draft.id}'),
                                  onPressed: () => _showReviewDialog(draft),
                                  child: const Text('Review'),
                                ),
                                IconButton(
                                  key: Key('reject_draft_${draft.id}'),
                                  tooltip: 'Reject Draft',
                                  icon: const Icon(
                                    Icons.close,
                                    color: AppColors.error,
                                  ),
                                  onPressed: () => ref
                                      .read(ocrControllerProvider.notifier)
                                      .rejectDraft(draft.id),
                                ),
                              ],
                            )
                          : const Chip(label: Text('Pending')),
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

class _ReviewDraftDialog extends StatefulWidget {
  const _ReviewDraftDialog({
    required this.draft,
    required this.categories,
  });

  final TransactionDraftItem draft;
  final List<CategoryItem> categories;

  @override
  State<_ReviewDraftDialog> createState() => _ReviewDraftDialogState();
}

class _ReviewDraftDialogState extends State<_ReviewDraftDialog> {
  late final TextEditingController _merchantController;
  late final TextEditingController _amountController;
  late final TextEditingController _notesController;
  late String _categoryId;

  @override
  void initState() {
    super.initState();
    _merchantController = TextEditingController(
      text: widget.draft.merchant ?? '',
    );
    _amountController = TextEditingController(
      text: widget.draft.amount.toStringAsFixed(0),
    );
    _notesController = TextEditingController(
      text: widget.draft.description ?? '',
    );
    _categoryId = widget.draft.suggestedCategoryId ??
        (widget.categories.isNotEmpty
            ? widget.categories.first.id
            : 'default-expense-category');
  }

  @override
  void dispose() {
    _merchantController.dispose();
    _amountController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Review & Approve Draft'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              key: const Key('review_merchant_field'),
              controller: _merchantController,
              decoration: const InputDecoration(labelText: 'Merchant'),
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              key: const Key('review_amount_field'),
              controller: _amountController,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(labelText: 'Amount (IDR)'),
            ),
            const SizedBox(height: AppSpacing.md),
            if (widget.categories.isNotEmpty) ...[
              DropdownButtonFormField<String>(
                initialValue:
                    widget.categories.any((c) => c.id == _categoryId)
                        ? _categoryId
                        : widget.categories.first.id,
                decoration: const InputDecoration(labelText: 'Category'),
                items: widget.categories
                    .map(
                      (c) => DropdownMenuItem(value: c.id, child: Text(c.name)),
                    )
                    .toList(),
                onChanged: (value) {
                  if (value != null) setState(() => _categoryId = value);
                },
              ),
              const SizedBox(height: AppSpacing.md),
            ],
            TextField(
              controller: _notesController,
              decoration: const InputDecoration(labelText: 'Notes'),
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
          key: const Key('confirm_approve_draft_button'),
          onPressed: () {
            final amount = double.tryParse(_amountController.text.trim()) ?? 0;
            if (amount <= 0) return;
            Navigator.of(context).pop((
              merchant: _merchantController.text.trim(),
              amount: amount,
              categoryId: _categoryId,
              notes: _notesController.text.trim(),
            ));
          },
          child: const Text('Approve & Save'),
        ),
      ],
    );
  }
}
