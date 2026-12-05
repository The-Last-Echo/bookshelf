import 'package:bookshelf/main.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('application starts with bottom navigation', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const BookshelfApp());
    await tester.pumpAndSettle();

    expect(find.text('Bibliothèque'), findsWidgets);
    expect(find.byIcon(Icons.bar_chart), findsOneWidget);

    await tester.tap(find.byIcon(Icons.bar_chart));
    await tester.pumpAndSettle();

    expect(find.text('Statistiques'), findsWidgets);
  });
}
