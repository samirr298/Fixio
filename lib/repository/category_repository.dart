import '../model/service_category_model.dart';

abstract class CategoryRepository {
  Future<List<ServiceCategory>> getCategories();
  Future<String> addCategory(ServiceCategory category);
}