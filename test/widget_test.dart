import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabkesath/core/data/seed_catalog.dart';
import 'package:sabkesath/core/utils/semantic_search.dart';
import 'package:sabkesath/main.dart';

void main() {
  testWidgets('SabkeSath boots cleanly to live slot board', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: SabkeSathApp()));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('DROP TO ROOM'), findsOneWidget);
    expect(find.text('UPCOMING DROPS'), findsOneWidget);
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
}
