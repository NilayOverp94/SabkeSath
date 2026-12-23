import 'dart:math' as math;
import '../models/models.dart';

/// Offline, zero-latency semantic & fuzzy search engine tuned for Indian hostel
/// quick-commerce queries.
///
/// Understands:
/// - Intent & Hinglish synonyms ("spicy", "chatpata", "thanda", "all nighter", "meetha", "gym")
/// - Price constraints ("under 30", "below 50", "₹20", "cheap")
/// - Typos & concatenated queries ("magi", "dairymilk", "kurkura", "redbul")
class SemanticCatalogSearch {
  const SemanticCatalogSearch._();

  static const List<(String label, String query)> quickIntents = [
    ('Spicy', 'spicy'),
    ('All-nighter', 'all nighter'),
    ('Under ₹30', 'under 30'),
    ('Sweet', 'sweet'),
    ('Midnight', 'midnight'),
    ('Cold drink', 'thanda'),
  ];

  /// Maps semantic keywords / intents to matching SKU slugs, categories, or terms.
  static const Map<String, List<String>> _synonyms = {
    'spicy': ['masala', 'chilli', 'hot', 'buldak', 'achaari', 'tango', 'kurkure', 'ramen', 'maggi', 'bhujia', 'chutney'],
    'chatpata': ['masala', 'achaari', 'tomato', 'chutney', 'kurkure', 'bingo', 'doritos', 'magic'],
    'masala': ['masala', 'maggi', 'yippee', 'cup', 'kurkure', 'lays'],
    'crispy': ['lays', 'kurkure', 'doritos', 'bingo', 'popcorn', 'bhujia', 'chips'],
    'crunchy': ['lays', 'kurkure', 'doritos', 'bingo', 'popcorn', 'bhujia', 'moong dal', 'hide'],
    'chips': ['lays', 'kurkure', 'doritos', 'bingo', 'popcorn'],
    'namkeen': ['bhujia', 'moong dal', 'aloo', 'haldiram', 'bikaji'],
    'movie': ['popcorn', 'doritos', 'lays', 'coke', 'pepsi', 'nachos'],
    'nacho': ['doritos'],
    'nachos': ['doritos'],
    'sweet': ['oreo', 'dark fantasy', 'good day', 'bourbon', 'parle', 'jim jam', 'hide', 'dairy milk', 'silk', 'kitkat', '5 star', 'snickers', 'perk', 'chocolate', 'rose milk', 'aamras'],
    'meetha': ['dairy milk', 'silk', 'kitkat', '5 star', 'snickers', 'perk', 'oreo', 'dark fantasy', 'chocolate', 'aamras'],
    'dessert': ['dairy milk', 'silk', 'dark fantasy', 'oreo', 'snickers', 'kitkat'],
    'chocolate': ['dairy milk', 'silk', 'kitkat', '5 star', 'snickers', 'perk', 'dark fantasy', 'bourbon', 'hide'],
    'gift': ['silk', 'dairy milk', 'snickers', 'dark fantasy'],
    'biscuit': ['oreo', 'good day', 'bourbon', 'parle', 'jim jam', 'hide', 'dark fantasy'],
    'cookie': ['oreo', 'hide', 'dark fantasy', 'good day'],
    'cold': ['coca-cola', 'coke', 'thums up', 'sprite', 'pepsi', 'mountain dew', 'red bull', 'monster', 'sting', 'amul kool', 'nescafe', 'paper boat', 'bisleri', 'water'],
    'thanda': ['coca-cola', 'coke', 'thums up', 'sprite', 'pepsi', 'mountain dew', 'red bull', 'monster', 'sting', 'amul kool', 'nescafe', 'paper boat', 'bisleri'],
    'drink': ['coca-cola', 'thums up', 'sprite', 'pepsi', 'mountain dew', 'red bull', 'monster', 'sting', 'amul kool', 'nescafe', 'paper boat', 'bisleri'],
    'soda': ['coca-cola', 'thums up', 'sprite', 'pepsi', 'mountain dew'],
    'fizz': ['coca-cola', 'thums up', 'sprite', 'pepsi', 'mountain dew', 'sting'],
    'zero': ['zero sugar', 'coke zero'],
    'diet': ['zero sugar', 'peanut butter'],
    'energy': ['red bull', 'monster', 'sting', 'nescafe', 'coffee'],
    'caffeine': ['red bull', 'monster', 'sting', 'nescafe', 'coffee', 'coca-cola', 'thums up'],
    'coffee': ['nescafe', 'red bull', 'monster'],
    'chai': ['parle-g', 'good day', 'bourbon', 'bread'],
    'all nighter': ['red bull', 'monster', 'sting', 'nescafe', 'maggi', 'buldak', 'cup', 'classmate', 'pentonic', 'highlighter', 'sticky'],
    'exam': ['red bull', 'monster', 'sting', 'nescafe', 'classmate', 'pentonic', 'highlighter', 'sticky', 'maggi'],
    'study': ['classmate', 'pentonic', 'highlighter', 'sticky', 'fevistik', 'notebook', 'nescafe', 'red bull'],
    'notes': ['classmate', 'sticky', 'highlighter', 'pentonic', 'notebook'],
    'pen': ['pentonic'],
    'notebook': ['classmate'],
    'write': ['pentonic', 'classmate', 'highlighter'],
    'glue': ['fevistik'],
    'midnight': ['maggi', 'yippee', 'cup', 'buldak', 'soup', 'doritos', 'lays', 'sting', 'red bull', 'cold coffee'],
    'late night': ['maggi', 'yippee', 'cup', 'buldak', 'soup', 'red bull', 'monster', 'nescafe', 'lays'],
    'hungry': ['maggi', 'yippee', 'cup', 'buldak', 'soup', 'bread', 'peanut butter', 'popcorn', 'bhujia'],
    'noodle': ['maggi', 'yippee', 'cup', 'buldak', 'ramen'],
    'noodles': ['maggi', 'yippee', 'cup', 'buldak', 'ramen'],
    'ramen': ['buldak', 'samyang', 'nissin', 'cup', 'maggi'],
    'korean': ['buldak', 'samyang'],
    'soup': ['knorr', 'tomato'],
    'breakfast': ['bread', 'peanut butter', 'parle-g', 'amul'],
    'protein': ['peanut butter', 'pintola', 'moong dal'],
    'gym': ['peanut butter', 'pintola', 'moong dal', 'bisleri'],
    'water': ['bisleri'],
    'juice': ['paper boat', 'aamras'],
    'mango': ['paper boat', 'aamras'],
    'milk': ['amul kool', 'rose milk'],
    'bath': ['dettol', 'soap', 'head & shoulders', 'shampoo'],
    'soap': ['dettol'],
    'shampoo': ['head & shoulders'],
    'hair': ['head & shoulders'],
    'clean': ['dettol', 'handwash', 'tissue', 'colgate'],
    'hygiene': ['dettol', 'handwash', 'tissue', 'colgate'],
    'paste': ['colgate'],
    'toothpaste': ['colgate'],
    'teeth': ['colgate'],
    'tissue': ['origami'],
    'napkin': ['origami', 'tissue'],
    'battery': ['duracell'],
    'batteries': ['duracell'],
    'cell': ['duracell'],
    'cheap': ['_max_25'],
    'budget': ['_max_35'],
  };

  /// Returns filtered products sorted by semantic relevance score.
  static List<Product> filter(List<Product> products, String rawQuery) {
    final query = rawQuery.trim().toLowerCase();
    if (query.isEmpty) return products;

    // 1. Parse optional price intent: "under 30", "below 50", "<= 20", "₹20"
    int? maxPaise;
    int? exactPaise;
    final underMatch =
        RegExp(r'(?:under|below|less than|<=?)\s*₹?\s*(\d+)').firstMatch(query);
    if (underMatch != null) {
      maxPaise = (int.tryParse(underMatch.group(1)!) ?? 0) * 100;
    } else if (RegExp(r'^₹?\s*\d{1,3}$').hasMatch(query)) {
      final numVal = int.tryParse(query.replaceAll(RegExp(r'[^0-9]'), ''));
      if (numVal != null) exactPaise = numVal * 100;
    }

    final cleanQuery = query
        .replaceAll(RegExp(r'(?:under|below|less than|<=?)\s*₹?\s*\d+'), '')
        .replaceAll('₹', '')
        .trim();

    if (cleanQuery == 'cheap') maxPaise = 2500;
    if (cleanQuery == 'budget') maxPaise = 3500;

    final tokens = cleanQuery
        .split(RegExp(r'\s+'))
        .where((t) => t.isNotEmpty)
        .toList();

    // Expand phrase-level synonyms (e.g. "all nighter", "late night")
    final expandedTerms = <String>{};
    _synonyms.forEach((key, vals) {
      if (cleanQuery.contains(key)) {
        for (final v in vals) {
          if (v == '_max_25') {
            maxPaise ??= 2500;
          } else if (v == '_max_35') {
            maxPaise ??= 3500;
          } else {
            expandedTerms.add(v);
          }
        }
      }
    });

    final scored = <(Product, int)>[];
    final cap = maxPaise;
    for (final p in products) {
      if (cap != null && p.mrpPaise > cap) continue;

      final hay =
          '${p.name} ${p.brand} ${p.variantLabel} ${p.categorySlug.replaceAll('-', ' ')}'
              .toLowerCase();
      final hayCompact = hay.replaceAll(RegExp(r'[^a-z0-9]'), '');
      final words = hay.split(RegExp(r'[^a-z0-9]+')).where((w) => w.isNotEmpty).toList();

      var score = 0;

      if (exactPaise != null) {
        if (p.mrpPaise == exactPaise) {
          score += 90;
        } else if (p.mrpPaise <= exactPaise) {
          score += 30;
        }
      }

      if (tokens.isEmpty && (maxPaise != null || exactPaise != null)) {
        if (maxPaise != null) score += 60 - (p.mrpPaise ~/ 500);
        if (score > 0) scored.add((p, score));
        continue;
      }

      // Direct full-phrase boost
      if (cleanQuery.isNotEmpty) {
        final qCompact = cleanQuery.replaceAll(RegExp(r'[^a-z0-9]'), '');
        if (p.name.toLowerCase() == cleanQuery) {
          score += 120;
        } else if (p.name.toLowerCase().startsWith(cleanQuery)) {
          score += 85;
        } else if (hay.contains(cleanQuery)) {
          score += 65;
        } else if (qCompact.length >= 3 && hayCompact.contains(qCompact)) {
          score += 55;
        }
      }

      // Synonym/intent hits
      for (final term in expandedTerms) {
        if (hay.contains(term)) {
          score += 42;
        }
      }

      // Token-level exact + prefix + typo-tolerant fuzzy matching
      for (final tok in tokens) {
        if (tok.length <= 1) continue;
        if (words.any((w) => w == tok)) {
          score += 38;
        } else if (words.any((w) => w.startsWith(tok))) {
          score += 28;
        } else if (hay.contains(tok)) {
          score += 20;
        } else if (_synonyms.containsKey(tok)) {
          if (_synonyms[tok]!.any((s) => hay.contains(s))) {
            score += 35;
          }
        } else if (tok.length >= 3) {
          // Typo tolerance via bounded Levenshtein distance
          final maxDist = tok.length >= 6 ? 2 : 1;
          final matchedFuzzy = words.any(
            (w) => (w.length - tok.length).abs() <= maxDist && _levenshtein(tok, w) <= maxDist,
          );
          if (matchedFuzzy) {
            score += 18;
          }
        }
      }

      if (score > 0) {
        // Light boost for in-stock items so available SKUs surface first
        if (p.inStock) score += 5;
        scored.add((p, score));
      }
    }

    scored.sort((a, b) {
      final cmp = b.$2.compareTo(a.$2);
      return cmp != 0 ? cmp : a.$1.mrpPaise.compareTo(b.$1.mrpPaise);
    });
    return scored.map((e) => e.$1).toList();
  }

  static int _levenshtein(String a, String b) {
    if (a == b) return 0;
    if (a.isEmpty) return b.length;
    if (b.isEmpty) return a.length;
    final prev = List<int>.generate(b.length + 1, (i) => i);
    for (var i = 0; i < a.length; i++) {
      var corner = prev[0];
      prev[0] = i + 1;
      for (var j = 0; j < b.length; j++) {
        final upper = prev[j + 1];
        final cost = a[i] == b[j] ? 0 : 1;
        prev[j + 1] = math.min(
          math.min(prev[j] + 1, upper + 1),
          corner + cost,
        );
        corner = upper;
      }
    }
    return prev[b.length];
  }
}
