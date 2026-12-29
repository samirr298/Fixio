import 'package:fixio/model/service_category_model.dart';
import 'package:fixio/model/service_model.dart';
import 'package:fixio/repository/category_repository.dart';
import 'package:fixio/repository/service_repository.dart';
import 'package:fixio/view/categories/service_categories.dart';
import 'package:fixio/viewmodel/categories_viewmodel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

void main() {
  testWidgets('shows one service section with category sub-services nested', (
    tester,
  ) async {
    final categoryViewModel =
        CategoryViewModel(categoryRepository: _FakeCategoryRepository())
          ..categories = [
            ServiceCategory(
              id: 'plumbing-category',
              title: 'Plumbing',
              icon: 'plumbing',
              subServices: const ['Pipe Repair', 'Drain Cleaning'],
              isPopular: false,
            ),
          ];
    addTearDown(categoryViewModel.dispose);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<ServiceRepository>.value(
            value: _FakeServiceRepository([
              _service('plumbing', 'Plumbing'),
              _service('electrical', 'Electrical'),
            ]),
          ),
          ChangeNotifierProvider<CategoryViewModel>.value(
            value: categoryViewModel,
          ),
        ],
        child: const MaterialApp(home: CategoriesScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Choose a service'), findsOneWidget);
    expect(find.text('Core Diagnostics & Repairs'), findsNothing);
    expect(find.text('Plumbing'), findsOneWidget);
    expect(find.text('Electrical'), findsOneWidget);
    expect(find.text('Pipe Repair'), findsOneWidget);
    expect(find.text('Drain Cleaning'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

Service _service(String id, String title) {
  return Service(
    id: id,
    title: title,
    categoryId: 'category-$id',
    isActive: true,
  );
}

class _FakeServiceRepository implements ServiceRepository {
  _FakeServiceRepository(this.services);

  final List<Service> services;

  @override
  Future<List<Service>> getServices() async => services;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeCategoryRepository implements CategoryRepository {
  @override
  Future<List<ServiceCategory>> getCategories() async => const [];

  @override
  Future<String> addCategory(ServiceCategory category) async => 'new-category';
}
