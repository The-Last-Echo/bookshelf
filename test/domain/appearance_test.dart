import 'package:bookshelf/domain/models/appearance.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('appearance reads missing and unknown values as system', () {
    expect(Appearance.fromStorageValue(null), Appearance.system);
    expect(Appearance.fromStorageValue('unrecognized'), Appearance.system);
  });

  test('appearance reads each stored choice', () {
    expect(Appearance.fromStorageValue('system'), Appearance.system);
    expect(Appearance.fromStorageValue('light'), Appearance.light);
    expect(Appearance.fromStorageValue('dark'), Appearance.dark);
  });
}
