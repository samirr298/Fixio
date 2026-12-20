
import 'package:flutter/material.dart';
import '../../model/service_category_model.dart';
import '../../viewmodel/categories_viewmodel.dart';

class AddCategoryScreen extends StatefulWidget {
  const AddCategoryScreen({super.key});

  @override
  State<AddCategoryScreen> createState() =>
      _AddCategoryScreenState();
}

class _AddCategoryScreenState extends State<AddCategoryScreen> {
  final _formKey = GlobalKey<FormState>();

  final TextEditingController _titleController =
  TextEditingController();

  final TextEditingController _servicesController =
  TextEditingController();

  final CategoryViewModel _categoryViewModel = CategoryViewModel();

  String selectedIcon = 'plumbing';
  bool isPopular = false;

  @override
  void initState() {
    super.initState();



    _categoryViewModel.addListener(() {
      if (mounted) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _titleController.dispose();
    _servicesController.dispose();
    _categoryViewModel.dispose();
    super.dispose();
  }

  Future<void> _saveCategory() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final category = ServiceCategory(
      id: '',
      title: _titleController.text.trim(),
      icon: selectedIcon,
      subServices: _servicesController.text
          .split(',')
          .map((service) => service.trim())
          .where((service) => service.isNotEmpty)
          .toList(),
      isPopular: isPopular,
    );

    final success =
    await _categoryViewModel.addCategory(category);

    if (!mounted) return;

    if (success) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Category added successfully!'),
        ),
      );

      Navigator.pop(context, true);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _categoryViewModel.errorMessage ??
                'Failed to add category. Please try again.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Add Category'),
      ),

      body: Padding(
        padding: const EdgeInsets.all(16),

        child: Form(
          key: _formKey,

          child: Column(
            children: [
              // Category Name
              TextFormField(
                controller: _titleController,
                decoration: const InputDecoration(
                  labelText: 'Category Name',
                  hintText: 'e.g. Plumbing',
                  border: OutlineInputBorder(),
                ),

                validator: (value) {
                  if (value == null ||
                      value.trim().isEmpty) {
                    return 'Please enter a category name';
                  }

                  return null;
                },
              ),

              const SizedBox(height: 16),

              // Sub-services
              TextFormField(
                controller: _servicesController,
                decoration: const InputDecoration(
                  labelText: 'Sub-services',
                  hintText:
                  'Pipe Repair, Tap Repair, Drain Cleaning',
                  border: OutlineInputBorder(),
                ),
              ),

              const SizedBox(height: 16),

              // Category Icon
              DropdownButtonFormField<String>(
                value: selectedIcon,
                decoration: const InputDecoration(
                  labelText: 'Category Icon',
                  border: OutlineInputBorder(),
                ),

                items: const [
                  DropdownMenuItem(
                    value: 'plumbing',
                    child: Text('Plumbing'),
                  ),
                  DropdownMenuItem(
                    value: 'bolt',
                    child: Text('Electrical'),
                  ),
                  DropdownMenuItem(
                    value: 'kitchen',
                    child: Text('Kitchen'),
                  ),
                  DropdownMenuItem(
                    value: 'ac_unit',
                    child: Text('Air Conditioning'),
                  ),
                  DropdownMenuItem(
                    value: 'handyman',
                    child: Text('Repair'),
                  ),
                  DropdownMenuItem(
                    value: 'paint',
                    child: Text('Painting'),
                  ),
                ],

                onChanged: (value) {
                  if (value == null) return;

                  setState(() {
                    selectedIcon = value;
                  });
                },
              ),

              const SizedBox(height: 16),

              // Popular Switch
              SwitchListTile(
                title: const Text('Mark as Popular'),
                subtitle: const Text(
                  'Show this category as popular',
                ),
                value: isPopular,

                onChanged: (value) {
                  setState(() {
                    isPopular = value;
                  });
                },
              ),

              const SizedBox(height: 24),

              // Add Category Button
              SizedBox(
                width: double.infinity,

                child: ElevatedButton(
                  onPressed:
                  _categoryViewModel.isAddingCategory
                      ? null
                      : _saveCategory,

                  child:
                  _categoryViewModel.isAddingCategory
                      ? const CircularProgressIndicator()
                      : const Text('Add Category'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
