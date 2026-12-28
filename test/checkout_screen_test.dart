import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sabkesath/core/data/seed_catalog.dart';
import 'package:sabkesath/core/state/app_state.dart';
import 'package:sabkesath/core/theme/app_theme.dart';
import 'package:sabkesath/features/student/checkout_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets(
    'Empty cart clears catalog and custom items only after confirmation',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final container = ProviderContainer.test(
        overrides: [sharedPrefsProvider.overrideWithValue(prefs)],
      );
      container.read(sabkeProvider.notifier)
        ..setQty(kSeedProducts.first.id, 2)
        ..addCustomItem(
          itemName: 'Notebook',
          quantity: 1,
          maxBudgetPaise: 5000,
        );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: SabkeTheme.light(),
            home: const CheckoutScreen(),
          ),
        ),
      );

      await tester.tap(find.text('EMPTY CART'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(container.read(sabkeProvider).cartCount, 3);

      await tester.tap(find.text('EMPTY CART'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Remove all'));
      await tester.pumpAndSettle();
      expect(find.text('Your cart is empty'), findsOneWidget);
      expect(find.text('EMPTY CART'), findsNothing);
      expect(container.read(sabkeProvider).cartSubtotalPaise, 0);

      // Reload from preferences to check that neither item comes back.
      await tester.pumpWidget(const SizedBox.shrink());
      expect(container.refresh(sabkeProvider).cartCount, 0);
    },
  );
}
