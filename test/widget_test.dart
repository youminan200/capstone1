import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:findy_app/main.dart';

void main() {
  testWidgets('FindyApp launches successfully', (WidgetTester tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: FindyApp(),
      ),
    );
    expect(find.text('Findy'), findsWidgets);
  });
}
