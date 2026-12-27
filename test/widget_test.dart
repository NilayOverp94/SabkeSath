import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabkesath/core/data/seed_catalog.dart';
import 'package:sabkesath/core/motion/fly_to_cart.dart';
import 'package:sabkesath/core/theme/app_theme.dart';
import 'package:sabkesath/core/utils/semantic_search.dart';
import 'package:sabkesath/core/widgets/home_atmosphere.dart';
import 'package:sabkesath/core/widgets/sabke_widgets.dart';
import 'package:sabkesath/features/student/lucky_winter_screen.dart';
import 'package:sabkesath/features/student/orders_and_profile.dart';
import 'package:sabkesath/features/student/promo_popups.dart';
import 'package:sabkesath/main.dart';

void main() {
  testWidgets('SabkeSath boots cleanly to live slot board', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: SabkeSathApp()));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('DROP TO ROOM'), findsOneWidget);
    expect(find.text('UPCOMING DROPS'), findsOneWidget);
  });

  testWidgets('Passwordless OTP login handles touch, keyboard & reduced motion', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: SabkeTheme.light(),
          home: const MediaQuery(
            data: MediaQueryData(disableAnimations: true),
            child: LoginScreen(),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));

    // Resting state: phone field + Send OTP pill (Google auth hidden for now, no password!)
    expect(find.text('Welcome to SabkeSath'), findsOneWidget);
    expect(find.text('Send OTP'), findsOneWidget);
    expect(find.text('Continue with Google'), findsNothing);

    // Invalid short number shows inline validation
    await tester.enterText(find.byType(TextField).first, '12345');
    await tester.tap(find.text('Send OTP'));
    await tester.pump();
    expect(find.text('Enter a valid 10-digit Indian mobile number.'), findsOneWidget);

    // Valid number + keyboard submit reveals anchored OTP field & rolling countdown
    await tester.enterText(find.byType(TextField).first, '9876543210');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(find.text('Enter 6-digit OTP'), findsOneWidget);
    expect(find.text('Verify & continue'), findsOneWidget);
    expect(find.text('Resend 02:00'), findsOneWidget);

    // Cleanly cancel timer before test exits
    await tester.tap(find.text('Change number'));
    await tester.pump();
  });

  test('Catalog has 62 SKUs after removing the 6 excluded items', () {
    expect(kSeedProducts.length, 62);
    final skus = kSeedProducts.map((p) => p.skuCode).toSet();
    expect(skus.contains('REYN-TX-1PK'), isFalse);
    expect(skus.contains('ORLB-TB-1PK'), isFalse);
    expect(skus.contains('A4PR-SH-50'), isFalse);
    expect(skus.contains('MTR-PH-80G'), isFalse);
    expect(skus.contains('NIVA-LB-4.8G'), isFalse);
    expect(skus.contains('ORS-AP-200ML'), isFalse);
  });

  test('Semantic search handles intents, Hinglish, typos, and price caps', () {
    final spicy = SemanticCatalogSearch.filter(kSeedProducts, 'spicy');
    expect(spicy.any((p) => p.skuCode == 'LAYS-MM-48G'), isTrue);

    final allNighter = SemanticCatalogSearch.filter(kSeedProducts, 'all nighter');
    expect(allNighter.any((p) => p.skuCode == 'REDB-ORG-250ML'), isTrue);

    final typo = SemanticCatalogSearch.filter(kSeedProducts, 'kurkura');
    expect(typo.any((p) => p.skuCode == 'KURK-MM-75G'), isTrue);

    final under30 = SemanticCatalogSearch.filter(kSeedProducts, 'under 30');
    expect(under30.isNotEmpty, isTrue);
    expect(under30.every((p) => p.mrpPaise <= 3000), isTrue);
  });

  testWidgets('FlyToCartHost + MorphingCartStepper launch without ParentData crash or overflow', (tester) async {
    final targetKey = GlobalKey();
    int qty = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: SabkeTheme.light(),
        home: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: Scaffold(
            body: FlyToCartHost(
              targetKey: targetKey,
              child: Stack(
                children: [
                  Positioned(
                    top: 120,
                    left: 120,
                    child: StatefulBuilder(
                      builder: (context, setState) => Builder(
                        builder: (btnCtx) => MorphingCartStepper(
                          qty: qty,
                          size: 34,
                          expandedWidth: 92,
                          onAdd: () {
                            FlyToCartScope.of(context)?.launch(
                              fromContext: btnCtx,
                              product: kSeedProducts.first,
                            );
                            setState(() => qty += 1);
                          },
                          onRemove: () => setState(() => qty = (qty - 1).clamp(0, 9)),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: 20,
                    right: 20,
                    child: SizedBox(key: targetKey, width: 120, height: 48),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.byIcon(Icons.add_rounded));
    await tester.pump();
    // Even with OS disableAnimations=true, the flying arc token still animates!
    expect(find.byType(Transform), findsWidgets);
    await tester.pump(const Duration(milliseconds: 120));
    await tester.pump(const Duration(milliseconds: 260));
    await tester.pump(const Duration(milliseconds: 400));
    expect(qty, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('AtmosphericHeader keeps animating even when disableAnimations is true', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: SabkeTheme.light(),
        home: const MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: Scaffold(
            body: AtmosphericHeader(
              season: SeasonTheme.winterSnow,
              child: SizedBox(height: 120, child: Text('Header')),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.byType(RepaintBoundary), findsWidgets);
    expect(find.byType(AnimatedBuilder), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('LuckyWinterScreen renders event page, queue & T&Cs without ParentData error', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: SabkeTheme.light(),
          home: const LuckyWinterScreen(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('LUCKY WINTER'), findsOneWidget);
    expect(find.text('Win ₹1,000'), findsOneWidget);
    expect(find.text('Entered so far'), findsOneWidget);
    expect(find.text('Participant names are kept private.'), findsOneWidget);
    expect(find.text('TERMS & CONDITIONS'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Tap raffle pass for spark burst
    await tester.tap(find.text('SABKESATH RAFFLE'));
    await tester.pump(const Duration(milliseconds: 250));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Sequential launch popups show Lucky Winter (1/2) then Free Coke (2/2)', (tester) async {
    resetLaunchPromosForTest();
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: SabkeTheme.light(),
          home: Scaffold(
            body: Builder(
              builder: (ctx) => Center(
                child: ElevatedButton(
                  onPressed: () => showLaunchPromoPopupsIfNeeded(ctx),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('1/2'), findsOneWidget);
    expect(find.textContaining('LUCKY WINTER'), findsOneWidget);
    expect(find.text('Win ₹1,000'), findsOneWidget);
    expect(find.text('See Raffle'), findsOneWidget);

    await tester.tap(find.text('Next Offer →'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('2/2'), findsOneWidget);
    expect(find.textContaining('FREE Coke on'), findsOneWidget);

    await tester.tap(find.text('Maybe later'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('2/2'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Free Coke unlocked popup renders cleanly and dismisses', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: SabkeTheme.light(),
        home: Scaffold(
          body: Builder(
            builder: (ctx) => Center(
              child: ElevatedButton(
                onPressed: () => showFreeCokeUnlockedPopup(ctx),
                child: const Text('Unlock'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Unlock'));
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('FREE GIFT UNLOCKED'), findsOneWidget);
    expect(find.textContaining('Hurray! You unlocked'), findsOneWidget);
    expect(find.text('Got it'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Got it'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('FREE GIFT UNLOCKED'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
