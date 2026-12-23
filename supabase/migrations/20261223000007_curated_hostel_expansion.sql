-- ============================================================================
-- Migration 007: Curated Hostel Catalog Expansion + Shop-Only Availability Flag
-- Project: SabkeSath
-- Notes:
--   - Adds category 'dairy-eggs-fresh' (Dairy, Eggs & Fresh)
--   - Adds products.is_shop_only (true for fresh dairy, eggs, bread, bananas,
--     frozen snacks — shown unavailable on 9:00 PM / 11:30 PM online slots)
--   - Upserts 42 curated, non-duplicate SKUs from the user's Bengaluru/hostel
--     CSV using MRP/clean rounded rupee prices (no placehold.co dummy URLs).
-- ============================================================================

-- 1. Add shop-only flag for 6–7 PM local shop runs
ALTER TABLE public.products
  ADD COLUMN IF NOT EXISTS is_shop_only boolean NOT NULL DEFAULT false;

-- 2. Add new category cleanly
INSERT INTO public.categories (slug, name, sort_order, is_active)
VALUES ('dairy-eggs-fresh', 'Dairy, Eggs & Fresh', 5, true)
ON CONFLICT (slug) DO UPDATE SET
  name = EXCLUDED.name,
  is_active = true;

-- 3. Mark any existing bread item as shop-only
UPDATE public.products
SET is_shop_only = true
WHERE lower(name) LIKE '%white bread%';

-- 4. Upsert curated non-duplicate SKUs
WITH new_skus (
  sku_code, category_slug, name, variant_label, brand, mrp_paise, sort_order, is_shop_only
) AS (
  VALUES
    -- Dairy, Eggs & Fresh (shop-only for fresh/frozen/eggs/bread/banana; shelf-stable UHT/ghee available all slots)
    ('DRY-NAN-TON500',  'dairy-eggs-fresh', 'Nandini Toned Milk',           '500ml',   'Nandini',    2700,  1,  true),
    ('DRY-NAN-TON1L',   'dairy-eggs-fresh', 'Nandini Toned Milk',           '1L',      'Nandini',    5400,  2,  true),
    ('DRY-NAN-SHUB1L',  'dairy-eggs-fresh', 'Nandini Shubham Milk',         '1L',      'Nandini',    6400,  3,  true),
    ('DRY-NAN-GL180',   'dairy-eggs-fresh', 'Nandini GoodLife UHT Milk',    '180ml',   'Nandini',    1300,  4,  false),
    ('DRY-NAN-GL500',   'dairy-eggs-fresh', 'Nandini GoodLife UHT Milk',    '500ml',   'Nandini',    3700,  5,  false),
    ('DRY-NAN-GL1L',    'dairy-eggs-fresh', 'Nandini GoodLife UHT Tetra',   '1L',      'Nandini',    7900,  6,  false),
    ('DRY-NAN-CURD500', 'dairy-eggs-fresh', 'Nandini Plain Curd',           '500g',    'Nandini',    3300,  7,  true),
    ('DRY-NAN-BMLK200', 'dairy-eggs-fresh', 'Nandini Buttermilk',           '200ml',   'Nandini',    1200,  8,  true),
    ('DRY-NAN-LAS200',  'dairy-eggs-fresh', 'Nandini Lassi',                '200ml',   'Nandini',    1600,  9,  true),
    ('DRY-NAN-PAN200',  'dairy-eggs-fresh', 'Nandini Fresh Paneer',         '200g',    'Nandini',   11500, 10,  true),
    ('DRY-NAN-GHEE200', 'dairy-eggs-fresh', 'Nandini Pure Ghee Jar',        '200ml',   'Nandini',   18000, 11,  false),
    ('DRY-AML-BUT100',  'dairy-eggs-fresh', 'Amul Salted Butter',           '100g',    'Amul',       6600, 12,  true),
    ('DRY-AML-TAZ1L',   'dairy-eggs-fresh', 'Amul Taaza UHT Milk',          '1L',      'Amul',       8000, 13,  false),
    ('DRY-MM-CURD400',  'dairy-eggs-fresh', 'Milky Mist Plain Curd',        '400g',    'Milky Mist', 4500, 14,  true),
    ('EGG-FRM-W6',      'dairy-eggs-fresh', 'Farm Fresh White Eggs',        '6 pcs',   'Farm Fresh', 7500, 15,  true),
    ('EGG-FRM-W12',     'dairy-eggs-fresh', 'Farm Fresh White Eggs',        '12 pcs',  'Farm Fresh',14500, 16,  true),
    ('BRD-MOD-SW250',   'dairy-eggs-fresh', 'Modern Sweet White Bread',     '250g',    'Modern',     3000, 17,  true),
    ('FRS-BAN-R6',      'dairy-eggs-fresh', 'Robusta Banana',               '6 pcs',   'Fresh',      2900, 18,  true),
    ('FRS-BAN-R12',     'dairy-eggs-fresh', 'Robusta Banana',               '12 pcs',  'Fresh',      5400, 19,  true),
    ('FRZ-MCC-AT760',   'dairy-eggs-fresh', 'McCain Aloo Tikki',            '760g',    'McCain',    25600, 20,  true),

    -- Cold Drinks, Water & Energy
    ('DRY-AML-KOOLCF',  'cold-drinks-energy', 'Amul Kool Cafe Coffee Tin',  '1 tin',   'Amul',       3500, 20,  false),
    ('BEV-COKE-750',    'cold-drinks-energy', 'Coca-Cola Classic PET',      '750ml',   'Coca-Cola',  4000, 21,  false),
    ('BEV-COKE-1200',   'cold-drinks-energy', 'Coca-Cola Classic PET',      '1.2L',    'Coca-Cola',  7000, 22,  false),
    ('BEV-THUM-1250',   'cold-drinks-energy', 'Thums Up PET',               '1.25L',   'Thums Up',   5100, 23,  false),
    ('BEV-SPRT-1250',   'cold-drinks-energy', 'Sprite PET',                 '1.25L',   'Sprite',     5100, 24,  false),
    ('BEV-SPRZ-750',    'cold-drinks-energy', 'Sprite Zero Sugar PET',      '750ml',   'Sprite',     4000, 25,  false),
    ('BEV-SLIC-600',    'cold-drinks-energy', 'Slice Mango Drink PET',      '600ml',   'Slice',      3800, 26,  false),
    ('BEV-NIMB-350',    'cold-drinks-energy', '7Up Nimbooz Lemon PET',      '350ml',   'Nimbooz',    2300, 27,  false),
    ('BEV-KINL-SOD750', 'cold-drinks-energy', 'Kinley Club Soda PET',       '750ml',   'Kinley',     2000, 28,  false),
    ('WTR-BIS-2L',      'cold-drinks-energy', 'Bisleri Water Bottle',       '2L',      'Bisleri',    3000, 29,  false),
    ('WTR-BIS-5L',      'cold-drinks-energy', 'Bisleri Water Jar',          '5L',      'Bisleri',    8500, 30,  false),
    ('ENG-RBL-SF250',   'cold-drinks-energy', 'Red Bull Sugar Free Can',    '250ml',   'Red Bull',  12500, 31,  false),
    ('ENG-RBL-WM250',   'cold-drinks-energy', 'Red Bull Watermelon Can',    '250ml',   'Red Bull',  12500, 32,  false),
    ('ENG-MON-WH350',   'cold-drinks-energy', 'Monster Ultra White Can',    '350ml',   'Monster',   12500, 33,  false),
    ('ENG-HEL-CL250',   'cold-drinks-energy', 'HELL Classic Energy Can',    '250ml',   'HELL',       6500, 34,  false),

    -- Instant Food, Snacks & Chocolates
    ('NDL-SAM-HC70',    'instant-food-midnight', 'Samyang Buldak Cup',       '70g',    'Samyang',   13000, 20,  false),
    ('NDL-SAM-CB80',    'instant-food-midnight', 'Samyang Carbonara Cup',    '80g',    'Samyang',   13500, 21,  false),
    ('NDL-WAI-VM70',    'instant-food-midnight', 'Wai Wai Veg Masala Cup',   '70g',    'Wai Wai',    5400, 22,  false),
    ('SNK-DOR-SC75',    'chips-namkeen',         'Doritos Sweet Chilli',     '75g',    'Doritos',    5000, 20,  false),
    ('SNK-BNG-CH38',    'chips-namkeen',         'Bingo! Nachos with Dip',   '38g',    'Bingo!',     2000, 21,  false),
    ('CHC-CAD-SLKO',    'biscuits-chocolates',   'Dairy Milk Silk Oreo',     '58.5g',  'Cadbury',   10000, 20,  false),

    -- Daily Essentials / Health
    ('PRC-WHI-XL30',    'daily-essentials',      'Whisper Ultra Soft XL',    '30 pcs', 'Whisper',   14000, 20,  false),
    ('HHD-SRF-TL1L',    'daily-essentials',      'Surf Excel Matic Top Load','1L',     'Surf Excel',23500, 21,  false),
    ('HHD-GDK-FL11',    'daily-essentials',      'Good Knight Flash + Refill','1+45ml','Good Knight',12000,22,  false),
    ('HLT-VCK-VR105',   'daily-essentials',      'Vicks VapoRub Balm',       '105ml',  'Vicks',     16000, 23,  false)
)
INSERT INTO public.products (
  sku_code, category_id, name, variant_label, brand, mrp_paise, in_stock, is_archived, sort_order, is_shop_only
)
SELECT
  n.sku_code,
  c.id,
  n.name,
  n.variant_label,
  n.brand,
  n.mrp_paise,
  true,
  false,
  n.sort_order,
  n.is_shop_only
FROM new_skus n
JOIN public.categories c ON c.slug = n.category_slug
ON CONFLICT (sku_code) DO UPDATE SET
  category_id   = EXCLUDED.category_id,
  name          = EXCLUDED.name,
  variant_label = EXCLUDED.variant_label,
  brand         = EXCLUDED.brand,
  mrp_paise     = EXCLUDED.mrp_paise,
  sort_order    = EXCLUDED.sort_order,
  is_shop_only  = EXCLUDED.is_shop_only;
