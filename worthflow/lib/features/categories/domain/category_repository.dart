import '../../transactions/domain/transaction_models.dart';

abstract class CategoryRepository {
  Future<List<CategoryItem>> fetchCategories();

  Future<CategoryItem> createCategory({
    required String name,
    required String type,
  });

  Future<void> archiveCategory(String categoryId);
}
