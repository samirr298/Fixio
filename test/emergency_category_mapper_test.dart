import 'package:fixio/utils/emergency_category_mapper.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('maps canonical and legacy emergency categories', () {
    expect(
      EmergencyCategoryMapper.mapCategoryToServiceId('Pipe Repair'),
      'plumbing',
    );
    expect(
      EmergencyCategoryMapper.mapCategoryToServiceId('Burst Pipe / Flooding'),
      'plumbing',
    );
    expect(
      EmergencyCategoryMapper.mapCategoryToServiceId('Electrical Repair'),
      'electrical',
    );
    expect(
      EmergencyCategoryMapper.mapCategoryToServiceId('AC Repair'),
      'heating_ac',
    );
    expect(
      EmergencyCategoryMapper.mapCategoryToServiceId('Heating & AC'),
      'heating_ac',
    );
  });

  test('maps all canonical service IDs', () {
    for (final id in [
      'plumbing',
      'electrical',
      'heating_ac',
      'appliances',
      'carpentry',
      'painting',
    ]) {
      expect(EmergencyCategoryMapper.mapCategoryToServiceId(id), id);
    }
  });

  test('rejects unsupported category', () {
    expect(
      EmergencyCategoryMapper.mapCategoryToServiceId('Pet Grooming'),
      isNull,
    );
  });
}
