import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabkesath/main.dart';

void main() {
  testWidgets('SabkeSath boots cleanly to live slot board', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: SabkeSathApp()));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('SabkeSath'), findsWidgets);
  });
}
