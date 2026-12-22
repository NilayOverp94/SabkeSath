import '../models/models.dart';

const List<ProductCategory> kCategories = [
  ProductCategory(slug: 'chips-namkeen', name: 'Chips & Namkeen', shortLabel: 'Chips'),
  ProductCategory(slug: 'biscuits-chocolates', name: 'Biscuits & Chocolates', shortLabel: 'Biscuits'),
  ProductCategory(slug: 'cold-drinks-energy', name: 'Cold Drinks & Energy', shortLabel: 'Drinks'),
  ProductCategory(slug: 'instant-food-midnight', name: 'Instant Food & Midnight', shortLabel: 'Midnight'),
  ProductCategory(slug: 'stationery', name: 'Stationery', shortLabel: 'Stationery'),
  ProductCategory(slug: 'daily-essentials', name: 'Daily Essentials', shortLabel: 'Essentials'),
];

String categoryNameOf(String slug) => kCategories
    .firstWhere((c) => c.slug == slug, orElse: () => kCategories.first)
    .name;

/// All 68 distinct SKUs matching `supabase/seed.sql` & `catalog/hostel_catalog_seed.csv`.
const List<Product> kSeedProducts = [
  // Chips & Namkeen (14)
  Product(id: 'p1', skuCode: 'LAYS-MM-48G', categorySlug: 'chips-namkeen', name: "Lay's Magic Masala", variantLabel: '48g', brand: "Lay's", mrpPaise: 2000, sortOrder: 1),
  Product(id: 'p2', skuCode: 'LAYS-CS-48G', categorySlug: 'chips-namkeen', name: "Lay's Classic Salted", variantLabel: '48g', brand: "Lay's", mrpPaise: 2000, sortOrder: 2),
  Product(id: 'p3', skuCode: 'LAYS-SC-48G', categorySlug: 'chips-namkeen', name: "Lay's Cream & Onion", variantLabel: '48g', brand: "Lay's", mrpPaise: 2000, sortOrder: 3),
  Product(id: 'p4', skuCode: 'LAYS-ST-48G', categorySlug: 'chips-namkeen', name: "Lay's Tomato Tango", variantLabel: '48g', brand: "Lay's", mrpPaise: 2000, sortOrder: 4),
  Product(id: 'p5', skuCode: 'LAYS-MM-90G', categorySlug: 'chips-namkeen', name: "Lay's Magic Masala", variantLabel: '90g', brand: "Lay's", mrpPaise: 4000, sortOrder: 5),
  Product(id: 'p6', skuCode: 'KURK-MM-75G', categorySlug: 'chips-namkeen', name: 'Kurkure Masala Munch', variantLabel: '75g', brand: 'Kurkure', mrpPaise: 2000, sortOrder: 6),
  Product(id: 'p7', skuCode: 'KURK-GC-75G', categorySlug: 'chips-namkeen', name: 'Kurkure Green Chutney', variantLabel: '75g', brand: 'Kurkure', mrpPaise: 2000, sortOrder: 7),
  Product(id: 'p8', skuCode: 'BING-MC-46G', categorySlug: 'chips-namkeen', name: 'Bingo! Achaari Masti', variantLabel: '46g', brand: 'Bingo!', mrpPaise: 2000, sortOrder: 8),
  Product(id: 'p9', skuCode: 'DORT-NC-44G', categorySlug: 'chips-namkeen', name: 'Doritos Nacho Cheese', variantLabel: '44g', brand: 'Doritos', mrpPaise: 2000, sortOrder: 9),
  Product(id: 'p10', skuCode: 'DORT-SC-44G', categorySlug: 'chips-namkeen', name: 'Doritos Sweet Chilli', variantLabel: '44g', brand: 'Doritos', mrpPaise: 2000, sortOrder: 10),
  Product(id: 'p11', skuCode: 'HALD-AB-150G', categorySlug: 'chips-namkeen', name: "Haldiram's Aloo Bhujia", variantLabel: '150g', brand: "Haldiram's", mrpPaise: 5500, sortOrder: 11),
  Product(id: 'p12', skuCode: 'HALD-MB-150G', categorySlug: 'chips-namkeen', name: "Haldiram's Moong Dal", variantLabel: '150g', brand: "Haldiram's", mrpPaise: 5500, sortOrder: 12),
  Product(id: 'p13', skuCode: 'BIKJ-BJ-200G', categorySlug: 'chips-namkeen', name: 'Bikaji Bhujia', variantLabel: '200g', brand: 'Bikaji', mrpPaise: 6500, sortOrder: 13),
  Product(id: 'p14', skuCode: 'ACT2-BP-70G', categorySlug: 'chips-namkeen', name: 'Act II Golden Popcorn', variantLabel: '70g', brand: 'Act II', mrpPaise: 2000, sortOrder: 14),

  // Biscuits & Chocolates (14)
  Product(id: 'p15', skuCode: 'OREO-VN-120G', categorySlug: 'biscuits-chocolates', name: 'Oreo Vanilla Creme', variantLabel: '120g', brand: 'Oreo', mrpPaise: 3500, sortOrder: 1),
  Product(id: 'p16', skuCode: 'OREO-CH-120G', categorySlug: 'biscuits-chocolates', name: 'Oreo Chocolate Creme', variantLabel: '120g', brand: 'Oreo', mrpPaise: 3500, sortOrder: 2),
  Product(id: 'p17', skuCode: 'DRKF-CH-75G', categorySlug: 'biscuits-chocolates', name: 'Dark Fantasy Choco Fills', variantLabel: '75g', brand: 'Dark Fantasy', mrpPaise: 4000, sortOrder: 3),
  Product(id: 'p18', skuCode: 'BRTN-GD-100G', categorySlug: 'biscuits-chocolates', name: 'Good Day Cashew', variantLabel: '100g', brand: 'Britannia', mrpPaise: 2500, sortOrder: 4),
  Product(id: 'p19', skuCode: 'BRTN-BR-150G', categorySlug: 'biscuits-chocolates', name: 'Britannia Bourbon', variantLabel: '150g', brand: 'Britannia', mrpPaise: 3500, sortOrder: 5),
  Product(id: 'p20', skuCode: 'PRLG-GL-130G', categorySlug: 'biscuits-chocolates', name: 'Parle-G Gold', variantLabel: '130g', brand: 'Parle', mrpPaise: 2000, sortOrder: 6),
  Product(id: 'p21', skuCode: 'BRTN-JM-100G', categorySlug: 'biscuits-chocolates', name: 'Britannia Jim Jam', variantLabel: '100g', brand: 'Britannia', mrpPaise: 3500, sortOrder: 7),
  Product(id: 'p22', skuCode: 'HNSC-CC-100G', categorySlug: 'biscuits-chocolates', name: 'Hide & Seek Choco Chip', variantLabel: '100g', brand: 'Parle', mrpPaise: 3500, sortOrder: 8),
  Product(id: 'p23', skuCode: 'CDBY-DM-50G', categorySlug: 'biscuits-chocolates', name: 'Cadbury Dairy Milk', variantLabel: '50g', brand: 'Cadbury', mrpPaise: 4500, sortOrder: 9),
  Product(id: 'p24', skuCode: 'CDBY-SK-60G', categorySlug: 'biscuits-chocolates', name: 'Dairy Milk Silk', variantLabel: '60g', brand: 'Cadbury', mrpPaise: 8000, sortOrder: 10),
  Product(id: 'p25', skuCode: 'KIKT-4F-38G', categorySlug: 'biscuits-chocolates', name: 'KitKat 4 Finger', variantLabel: '38.5g', brand: 'Nestle', mrpPaise: 3000, sortOrder: 11),
  Product(id: 'p26', skuCode: 'CDBY-5S-40G', categorySlug: 'biscuits-chocolates', name: 'Cadbury 5 Star', variantLabel: '40g', brand: 'Cadbury', mrpPaise: 2000, sortOrder: 12),
  Product(id: 'p27', skuCode: 'SNKR-CH-45G', categorySlug: 'biscuits-chocolates', name: 'Snickers Bar', variantLabel: '45g', brand: 'Snickers', mrpPaise: 4000, sortOrder: 13),
  Product(id: 'p28', skuCode: 'CDBY-PK-28G', categorySlug: 'biscuits-chocolates', name: 'Cadbury Perk', variantLabel: '28g', brand: 'Cadbury', mrpPaise: 1500, sortOrder: 14),

  // Cold Drinks & Energy (14)
  Product(id: 'p29', skuCode: 'COKE-CAN-300ML', categorySlug: 'cold-drinks-energy', name: 'Coca-Cola Original Can', variantLabel: '300ml', brand: 'Coca-Cola', mrpPaise: 4000, sortOrder: 1),
  Product(id: 'p30', skuCode: 'COKE-ZR-300ML', categorySlug: 'cold-drinks-energy', name: 'Coca-Cola Zero Can', variantLabel: '300ml', brand: 'Coca-Cola', mrpPaise: 4000, sortOrder: 2),
  Product(id: 'p31', skuCode: 'THMP-PET-750ML', categorySlug: 'cold-drinks-energy', name: 'Thums Up Bottle', variantLabel: '750ml', brand: 'Thums Up', mrpPaise: 4500, sortOrder: 3),
  Product(id: 'p32', skuCode: 'SPRT-PET-750ML', categorySlug: 'cold-drinks-energy', name: 'Sprite Bottle', variantLabel: '750ml', brand: 'Sprite', mrpPaise: 4500, sortOrder: 4),
  Product(id: 'p33', skuCode: 'PEPS-CAN-250ML', categorySlug: 'cold-drinks-energy', name: 'Pepsi Original Can', variantLabel: '250ml', brand: 'Pepsi', mrpPaise: 3500, sortOrder: 5),
  Product(id: 'p34', skuCode: 'MDEW-PET-750ML', categorySlug: 'cold-drinks-energy', name: 'Mountain Dew Bottle', variantLabel: '750ml', brand: 'Mountain Dew', mrpPaise: 4500, sortOrder: 6),
  Product(id: 'p35', skuCode: 'REDB-ORG-250ML', categorySlug: 'cold-drinks-energy', name: 'Red Bull Energy', variantLabel: '250ml', brand: 'Red Bull', mrpPaise: 12500, sortOrder: 7),
  Product(id: 'p36', skuCode: 'MNST-GRN-350ML', categorySlug: 'cold-drinks-energy', name: 'Monster Energy Green', variantLabel: '350ml', brand: 'Monster', mrpPaise: 12500, sortOrder: 8),
  Product(id: 'p37', skuCode: 'STNG-RED-250ML', categorySlug: 'cold-drinks-energy', name: 'Sting Energy Berry', variantLabel: '250ml', brand: 'Sting', mrpPaise: 2000, sortOrder: 9),
  Product(id: 'p38', skuCode: 'AMUL-KL-200ML', categorySlug: 'cold-drinks-energy', name: 'Amul Kool Rose Milk', variantLabel: '200ml', brand: 'Amul', mrpPaise: 2500, sortOrder: 10),
  Product(id: 'p39', skuCode: 'NESC-CF-180ML', categorySlug: 'cold-drinks-energy', name: 'Nescafe Cold Coffee', variantLabel: '180ml', brand: 'Nescafe', mrpPaise: 4000, sortOrder: 11),
  Product(id: 'p40', skuCode: 'PBKR-LS-200ML', categorySlug: 'cold-drinks-energy', name: 'Paper Boat Aamras', variantLabel: '200ml', brand: 'Paper Boat', mrpPaise: 2500, sortOrder: 12),
  Product(id: 'p41', skuCode: 'BISL-WT-1L', categorySlug: 'cold-drinks-energy', name: 'Bisleri Mineral Water', variantLabel: '1L', brand: 'Bisleri', mrpPaise: 2000, sortOrder: 13),
  Product(id: 'p42', skuCode: 'ORS-AP-200ML', categorySlug: 'cold-drinks-energy', name: 'ORSL Apple Drink', variantLabel: '200ml', brand: 'ORSL', mrpPaise: 3500, sortOrder: 14),

  // Instant Food & Midnight (10)
  Product(id: 'p43', skuCode: 'MAGI-MS-70G', categorySlug: 'instant-food-midnight', name: 'Maggi Masala Noodles', variantLabel: '70g', brand: 'Maggi', mrpPaise: 1400, sortOrder: 1),
  Product(id: 'p44', skuCode: 'MAGI-MS-280G', categorySlug: 'instant-food-midnight', name: 'Maggi Masala 4-Pack', variantLabel: '280g', brand: 'Maggi', mrpPaise: 5600, sortOrder: 2),
  Product(id: 'p45', skuCode: 'YIPP-MS-60G', categorySlug: 'instant-food-midnight', name: 'YiPPee! Magic Masala', variantLabel: '60g', brand: 'YiPPee!', mrpPaise: 1500, sortOrder: 3),
  Product(id: 'p46', skuCode: 'CNMN-SP-70G', categorySlug: 'instant-food-midnight', name: 'Nissin Cup Masala', variantLabel: '70g', brand: 'Nissin', mrpPaise: 5000, sortOrder: 4),
  Product(id: 'p47', skuCode: 'CNMN-CH-70G', categorySlug: 'instant-food-midnight', name: 'Nissin Cup Spiced Chicken', variantLabel: '70g', brand: 'Nissin', mrpPaise: 5500, sortOrder: 5),
  Product(id: 'p48', skuCode: 'SMYG-BD-140G', categorySlug: 'instant-food-midnight', name: 'Samyang Buldak Ramen', variantLabel: '140g', brand: 'Samyang', mrpPaise: 14000, sortOrder: 6),
  Product(id: 'p49', skuCode: 'KNOR-TS-43G', categorySlug: 'instant-food-midnight', name: 'Knorr Tomato Soup', variantLabel: '43g', brand: 'Knorr', mrpPaise: 5500, sortOrder: 7),
  Product(id: 'p50', skuCode: 'MTR-PH-80G', categorySlug: 'instant-food-midnight', name: 'MTR 3-Min Poha', variantLabel: '80g', brand: 'MTR', mrpPaise: 4000, sortOrder: 8),
  Product(id: 'p51', skuCode: 'PINT-PB-350G', categorySlug: 'instant-food-midnight', name: 'Pintola Peanut Butter', variantLabel: '350g', brand: 'Pintola', mrpPaise: 14900, sortOrder: 9),
  Product(id: 'p52', skuCode: 'KISS-BR-400G', categorySlug: 'instant-food-midnight', name: 'Britannia White Bread', variantLabel: '400g', brand: 'Britannia', mrpPaise: 4500, sortOrder: 10),

  // Stationery (8)
  Product(id: 'p53', skuCode: 'CLSM-NB-172P', categorySlug: 'stationery', name: 'Classmate Notebook', variantLabel: '172 Pages', brand: 'Classmate', mrpPaise: 5500, sortOrder: 1),
  Product(id: 'p54', skuCode: 'CLSM-NB-300P', categorySlug: 'stationery', name: 'Classmate Spiral A4', variantLabel: '300 Pages', brand: 'Classmate', mrpPaise: 12000, sortOrder: 2),
  Product(id: 'p55', skuCode: 'REYN-TX-1PK', categorySlug: 'stationery', name: 'Reynolds Trimax Blue', variantLabel: 'Single', brand: 'Reynolds', mrpPaise: 6000, sortOrder: 3),
  Product(id: 'p56', skuCode: 'PENT-BL-5PK', categorySlug: 'stationery', name: 'Pentonic Ball Pen Blue', variantLabel: 'Pack of 5', brand: 'Pentonic', mrpPaise: 5000, sortOrder: 4),
  Product(id: 'p57', skuCode: 'CMLN-HL-1PK', categorySlug: 'stationery', name: 'Camlin Highlighter Yellow', variantLabel: 'Single', brand: 'Camlin', mrpPaise: 2500, sortOrder: 5),
  Product(id: 'p58', skuCode: 'STKY-NT-100', categorySlug: 'stationery', name: 'Sticky Notes 3x3 Pad', variantLabel: '100 Sheets', brand: 'Oddy', mrpPaise: 4000, sortOrder: 6),
  Product(id: 'p59', skuCode: 'A4PR-SH-50', categorySlug: 'stationery', name: 'JK Copier A4 Sheets', variantLabel: '50 Sheets', brand: 'JK Paper', mrpPaise: 5500, sortOrder: 7),
  Product(id: 'p60', skuCode: 'FEVS-GL-15G', categorySlug: 'stationery', name: 'Fevistik Glue Stick', variantLabel: '15g', brand: 'Pidilite', mrpPaise: 4000, sortOrder: 8),

  // Daily Essentials (8)
  Product(id: 'p61', skuCode: 'COLG-TP-100G', categorySlug: 'daily-essentials', name: 'Colgate Strong Teeth', variantLabel: '100g', brand: 'Colgate', mrpPaise: 6500, sortOrder: 1),
  Product(id: 'p62', skuCode: 'ORLB-TB-1PK', categorySlug: 'daily-essentials', name: 'Oral-B Soft Toothbrush', variantLabel: 'Single', brand: 'Oral-B', mrpPaise: 3500, sortOrder: 2),
  Product(id: 'p63', skuCode: 'DETL-SP-75G', categorySlug: 'daily-essentials', name: 'Dettol Original Soap', variantLabel: '75g', brand: 'Dettol', mrpPaise: 4000, sortOrder: 3),
  Product(id: 'p64', skuCode: 'DTOL-HW-200ML', categorySlug: 'daily-essentials', name: 'Dettol Handwash Pump', variantLabel: '200ml', brand: 'Dettol', mrpPaise: 9900, sortOrder: 4),
  Product(id: 'p65', skuCode: 'ORGM-TS-100', categorySlug: 'daily-essentials', name: 'Origami Face Tissues', variantLabel: '100 Pulls', brand: 'Origami', mrpPaise: 8500, sortOrder: 5),
  Product(id: 'p66', skuCode: 'DURC-AA-4PK', categorySlug: 'daily-essentials', name: 'Duracell Ultra AA', variantLabel: 'Pack of 4', brand: 'Duracell', mrpPaise: 12000, sortOrder: 6),
  Product(id: 'p67', skuCode: 'HDNS-SH-180ML', categorySlug: 'daily-essentials', name: 'Head & Shoulders Cool', variantLabel: '180ml', brand: 'H&S', mrpPaise: 18500, sortOrder: 7),
  Product(id: 'p68', skuCode: 'NIVA-LB-4.8G', categorySlug: 'daily-essentials', name: 'Nivea Lip Balm Original', variantLabel: '4.8g', brand: 'Nivea', mrpPaise: 14000, sortOrder: 8),
];
