import 'package:bookshelf/domain/price.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('converts whole and decimal prices to cents', () {
    expect(parsePriceToCents('12'), 1200);
    expect(parsePriceToCents('12,50'), 1250);
    expect(parsePriceToCents('12.5'), 1250);
    expect(parsePriceToCents('0,05'), 5);
  });

  test('throws a typed error for invalid and negative prices', () {
    expect(
      () => parsePriceToCents('12,345'),
      throwsA(
        isA<InvalidPriceException>().having(
          (error) => error.kind,
          'kind',
          PriceErrorKind.invalid,
        ),
      ),
    );
    expect(
      () => parsePriceToCents('-1'),
      throwsA(
        isA<InvalidPriceException>().having(
          (error) => error.kind,
          'kind',
          PriceErrorKind.negative,
        ),
      ),
    );
  });
}
