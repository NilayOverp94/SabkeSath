-- ============================================================================
-- Seed Data: SabkeSath (Settings, 3 IST Slots, 6 Categories, 68 Unique SKUs)
-- ============================================================================

INSERT INTO public.app_settings (
  id, app_name, merchant_upi_id,
  default_min_pool_paise, default_cutoff_lead_mins,
  enable_paisa_offset, require_payment_screenshot, post_cutoff_grace_seconds,
  convenience_fee_paise, room_delivery_fee_paise, late_night_fee_paise
)
VALUES (
  1, 'SabkeSath', '8920221807@superyes',
  19900, 10,
  false, false, 0,
  0, 0, 0
)
ON CONFLICT (id) DO NOTHING;

-- 3 Fixed Daily Slots (IST)
INSERT INTO public.slot_templates (code, label, drop_time_ist, day_offset, cutoff_lead_mins, default_min_pool_paise, sort_order)
VALUES
  ('3PM',  '3:00 PM Drop',  '15:00:00', 0, 10, 19900, 1),
  ('8PM',  '8:00 PM Drop',  '20:00:00', 0, 10, 19900, 2),
  ('12AM', '12:00 AM Drop', '00:00:00', 1, 10, 19900, 3)
ON CONFLICT (code) DO NOTHING;

-- 6 Core Categories
INSERT INTO public.categories (slug, name, sort_order)
VALUES
  ('chips-namkeen',        'Chips & Namkeen',        1),
  ('biscuits-chocolates',  'Biscuits & Chocolates',  2),
  ('cold-drinks-energy',   'Cold Drinks & Energy',   3),
  ('instant-food-midnight','Instant Food & Midnight',4),
  ('stationery',           'Stationery',             5),
  ('daily-essentials',     'Daily Essentials',       6)
ON CONFLICT (slug) DO NOTHING;

-- Dormant sample membership plan (inactive at launch)
INSERT INTO public.membership_plans (code, name, price_paise, duration_days, waives_convenience_fee, waives_room_delivery_fee, is_active)
VALUES ('SABKESATH-PASS-30D', 'SabkeSath Pass (30 Days)', 9900, 30, true, true, false)
ON CONFLICT (code) DO NOTHING;

-- 68 Distinct Hostel SKUs (direct SQL insert so seed runs cleanly without bypassing admin RPC auth)
INSERT INTO public.products (
  sku_code, category_id, name, variant_label, brand, mrp_paise, in_stock, sort_order
)
SELECT
  upper(trim(r.sku_code)),
  c.id,
  trim(r.name),
  trim(r.variant_label),
  NULLIF(trim(r.brand), ''),
  (r.mrp_rupees * 100)::int,
  true,
  r.sort_order
FROM jsonb_to_recordset('[
  {"sku_code":"LAYS-MM-48G","category_slug":"chips-namkeen","name":"Lay''s India''s Magic Masala","variant_label":"48g","brand":"Lay''s","mrp_rupees":20,"sort_order":1},
  {"sku_code":"LAYS-CS-48G","category_slug":"chips-namkeen","name":"Lay''s Classic Salted","variant_label":"48g","brand":"Lay''s","mrp_rupees":20,"sort_order":2},
  {"sku_code":"LAYS-SC-48G","category_slug":"chips-namkeen","name":"Lay''s American Style Cream & Onion","variant_label":"48g","brand":"Lay''s","mrp_rupees":20,"sort_order":3},
  {"sku_code":"LAYS-ST-48G","category_slug":"chips-namkeen","name":"Lay''s Spanish Tomato Tango","variant_label":"48g","brand":"Lay''s","mrp_rupees":20,"sort_order":4},
  {"sku_code":"LAYS-MM-90G","category_slug":"chips-namkeen","name":"Lay''s India''s Magic Masala","variant_label":"90g","brand":"Lay''s","mrp_rupees":40,"sort_order":5},
  {"sku_code":"KURK-MM-75G","category_slug":"chips-namkeen","name":"Kurkure Masala Munch","variant_label":"75g","brand":"Kurkure","mrp_rupees":20,"sort_order":6},
  {"sku_code":"KURK-GC-75G","category_slug":"chips-namkeen","name":"Kurkure Green Chutney","variant_label":"75g","brand":"Kurkure","mrp_rupees":20,"sort_order":7},
  {"sku_code":"BING-MC-46G","category_slug":"chips-namkeen","name":"Bingo! Mad Angles Achaari Masti","variant_label":"46g","brand":"Bingo!","mrp_rupees":20,"sort_order":8},
  {"sku_code":"DORT-NC-44G","category_slug":"chips-namkeen","name":"Doritos Nacho Cheese","variant_label":"44g","brand":"Doritos","mrp_rupees":20,"sort_order":9},
  {"sku_code":"DORT-SC-44G","category_slug":"chips-namkeen","name":"Doritos Sweet Chilli","variant_label":"44g","brand":"Doritos","mrp_rupees":20,"sort_order":10},
  {"sku_code":"HALD-AB-150G","category_slug":"chips-namkeen","name":"Haldiram''s Aloo Bhujia","variant_label":"150g","brand":"Haldiram''s","mrp_rupees":55,"sort_order":11},
  {"sku_code":"HALD-MB-150G","category_slug":"chips-namkeen","name":"Haldiram''s Moong Dal","variant_label":"150g","brand":"Haldiram''s","mrp_rupees":55,"sort_order":12},
  {"sku_code":"BIKJ-BJ-200G","category_slug":"chips-namkeen","name":"Bikaji Bhujia","variant_label":"200g","brand":"Bikaji","mrp_rupees":65,"sort_order":13},
  {"sku_code":"ACT2-BP-70G","category_slug":"chips-namkeen","name":"Act II Golden Sizzle Popcorn","variant_label":"70g","brand":"Act II","mrp_rupees":20,"sort_order":14},

  {"sku_code":"OREO-VN-120G","category_slug":"biscuits-chocolates","name":"Cadbury Oreo Vanilla Creme","variant_label":"120g","brand":"Oreo","mrp_rupees":35,"sort_order":1},
  {"sku_code":"OREO-CH-120G","category_slug":"biscuits-chocolates","name":"Cadbury Oreo Chocolate Creme","variant_label":"120g","brand":"Oreo","mrp_rupees":35,"sort_order":2},
  {"sku_code":"DRKF-CH-75G","category_slug":"biscuits-chocolates","name":"Sunfeast Dark Fantasy Choco Fills","variant_label":"75g","brand":"Dark Fantasy","mrp_rupees":40,"sort_order":3},
  {"sku_code":"BRTN-GD-100G","category_slug":"biscuits-chocolates","name":"Britannia Good Day Cashew","variant_label":"100g","brand":"Britannia","mrp_rupees":25,"sort_order":4},
  {"sku_code":"BRTN-BR-150G","category_slug":"biscuits-chocolates","name":"Britannia Bourbon","variant_label":"150g","brand":"Britannia","mrp_rupees":35,"sort_order":5},
  {"sku_code":"PRLG-GL-130G","category_slug":"biscuits-chocolates","name":"Parle-G Gold Biscuits","variant_label":"130g","brand":"Parle","mrp_rupees":20,"sort_order":6},
  {"sku_code":"BRTN-JM-100G","category_slug":"biscuits-chocolates","name":"Britannia Jim Jam","variant_label":"100g","brand":"Britannia","mrp_rupees":35,"sort_order":7},
  {"sku_code":"HNSC-CC-100G","category_slug":"biscuits-chocolates","name":"Hide & Seek Chocolate Chip","variant_label":"100g","brand":"Parle","mrp_rupees":35,"sort_order":8},
  {"sku_code":"CDBY-DM-50G","category_slug":"biscuits-chocolates","name":"Cadbury Dairy Milk","variant_label":"50g","brand":"Cadbury","mrp_rupees":45,"sort_order":9},
  {"sku_code":"CDBY-SK-60G","category_slug":"biscuits-chocolates","name":"Cadbury Dairy Milk Silk","variant_label":"60g","brand":"Cadbury","mrp_rupees":80,"sort_order":10},
  {"sku_code":"KIKT-4F-38G","category_slug":"biscuits-chocolates","name":"Nestle KitKat 4 Finger","variant_label":"38.5g","brand":"Nestle","mrp_rupees":30,"sort_order":11},
  {"sku_code":"CDBY-5S-40G","category_slug":"biscuits-chocolates","name":"Cadbury 5 Star","variant_label":"40g","brand":"Cadbury","mrp_rupees":20,"sort_order":12},
  {"sku_code":"SNKR-CH-45G","category_slug":"biscuits-chocolates","name":"Snickers Peanut Chocolate Bar","variant_label":"45g","brand":"Snickers","mrp_rupees":40,"sort_order":13},
  {"sku_code":"CDBY-PK-28G","category_slug":"biscuits-chocolates","name":"Cadbury Perk","variant_label":"28g","brand":"Cadbury","mrp_rupees":15,"sort_order":14},

  {"sku_code":"COKE-CAN-300ML","category_slug":"cold-drinks-energy","name":"Coca-Cola Original Can","variant_label":"300ml","brand":"Coca-Cola","mrp_rupees":40,"sort_order":1},
  {"sku_code":"COKE-ZR-300ML","category_slug":"cold-drinks-energy","name":"Coca-Cola Zero Sugar Can","variant_label":"300ml","brand":"Coca-Cola","mrp_rupees":40,"sort_order":2},
  {"sku_code":"THMP-PET-750ML","category_slug":"cold-drinks-energy","name":"Thums Up PET Bottle","variant_label":"750ml","brand":"Thums Up","mrp_rupees":45,"sort_order":3},
  {"sku_code":"SPRT-PET-750ML","category_slug":"cold-drinks-energy","name":"Sprite PET Bottle","variant_label":"750ml","brand":"Sprite","mrp_rupees":45,"sort_order":4},
  {"sku_code":"PEPS-CAN-250ML","category_slug":"cold-drinks-energy","name":"Pepsi Original Can","variant_label":"250ml","brand":"Pepsi","mrp_rupees":35,"sort_order":5},
  {"sku_code":"MDEW-PET-750ML","category_slug":"cold-drinks-energy","name":"Mountain Dew PET Bottle","variant_label":"750ml","brand":"Mountain Dew","mrp_rupees":45,"sort_order":6},
  {"sku_code":"REDB-ORG-250ML","category_slug":"cold-drinks-energy","name":"Red Bull Energy Drink","variant_label":"250ml","brand":"Red Bull","mrp_rupees":125,"sort_order":7},
  {"sku_code":"MNST-GRN-350ML","category_slug":"cold-drinks-energy","name":"Monster Energy Green","variant_label":"350ml","brand":"Monster","mrp_rupees":125,"sort_order":8},
  {"sku_code":"STNG-RED-250ML","category_slug":"cold-drinks-energy","name":"Sting Energy Berry","variant_label":"250ml","brand":"Sting","mrp_rupees":20,"sort_order":9},
  {"sku_code":"AMUL-KL-200ML","category_slug":"cold-drinks-energy","name":"Amul Kool Rose Milk","variant_label":"200ml","brand":"Amul","mrp_rupees":25,"sort_order":10},
  {"sku_code":"NESC-CF-180ML","category_slug":"cold-drinks-energy","name":"Nescafe Cold Coffee Can","variant_label":"180ml","brand":"Nescafe","mrp_rupees":40,"sort_order":11},
  {"sku_code":"PBKR-LS-200ML","category_slug":"cold-drinks-energy","name":"Paper Boat Aamras","variant_label":"200ml","brand":"Paper Boat","mrp_rupees":25,"sort_order":12},
  {"sku_code":"BISL-WT-1L","category_slug":"cold-drinks-energy","name":"Bisleri Mineral Water","variant_label":"1L","brand":"Bisleri","mrp_rupees":20,"sort_order":13},
  {"sku_code":"ORS-AP-200ML","category_slug":"cold-drinks-energy","name":"Electral / ORSL Apple Drink","variant_label":"200ml","brand":"ORSL","mrp_rupees":35,"sort_order":14},

  {"sku_code":"MAGI-MS-70G","category_slug":"instant-food-midnight","name":"Maggi 2-Minute Masala Noodles","variant_label":"70g","brand":"Maggi","mrp_rupees":14,"sort_order":1},
  {"sku_code":"MAGI-MS-280G","category_slug":"instant-food-midnight","name":"Maggi Masala Noodles (4-Pack)","variant_label":"280g","brand":"Maggi","mrp_rupees":56,"sort_order":2},
  {"sku_code":"YIPP-MS-60G","category_slug":"instant-food-midnight","name":"Sunfeast YiPPee! Magic Masala","variant_label":"60g","brand":"YiPPee!","mrp_rupees":15,"sort_order":3},
  {"sku_code":"CNMN-SP-70G","category_slug":"instant-food-midnight","name":"Nissin Cup Noodles Mazedaar Masala","variant_label":"70g","brand":"Nissin","mrp_rupees":50,"sort_order":4},
  {"sku_code":"CNMN-CH-70G","category_slug":"instant-food-midnight","name":"Nissin Cup Noodles Spiced Chicken","variant_label":"70g","brand":"Nissin","mrp_rupees":55,"sort_order":5},
  {"sku_code":"SMYG-BD-140G","category_slug":"instant-food-midnight","name":"Samyang Buldak Hot Chicken Ramen","variant_label":"140g","brand":"Samyang","mrp_rupees":140,"sort_order":6},
  {"sku_code":"KNOR-TS-43G","category_slug":"instant-food-midnight","name":"Knorr Classic Thick Tomato Soup","variant_label":"43g","brand":"Knorr","mrp_rupees":55,"sort_order":7},
  {"sku_code":"MTR-PH-80G","category_slug":"instant-food-midnight","name":"MTR 3-Minute Breakfast Poha","variant_label":"80g","brand":"MTR","mrp_rupees":40,"sort_order":8},
  {"sku_code":"PINT-PB-350G","category_slug":"instant-food-midnight","name":"Pintola Classic Peanut Butter Creamy","variant_label":"350g","brand":"Pintola","mrp_rupees":149,"sort_order":9},
  {"sku_code":"KISS-BR-400G","category_slug":"instant-food-midnight","name":"Britannia White Sandwich Bread","variant_label":"400g","brand":"Britannia","mrp_rupees":45,"sort_order":10},

  {"sku_code":"CLSM-NB-172P","category_slug":"stationery","name":"Classmate Single-Line Notebook","variant_label":"172 Pages","brand":"Classmate","mrp_rupees":55,"sort_order":1},
  {"sku_code":"CLSM-NB-300P","category_slug":"stationery","name":"Classmate Spiral Notebook (A4)","variant_label":"300 Pages","brand":"Classmate","mrp_rupees":120,"sort_order":2},
  {"sku_code":"REYN-TX-1PK","category_slug":"stationery","name":"Reynolds Trimax Blue Gel Pen","variant_label":"Single","brand":"Reynolds","mrp_rupees":60,"sort_order":3},
  {"sku_code":"PENT-BL-5PK","category_slug":"stationery","name":"Pentonic Ball Pen Blue","variant_label":"Pack of 5","brand":"Pentonic","mrp_rupees":50,"sort_order":4},
  {"sku_code":"CMLN-HL-1PK","category_slug":"stationery","name":"Camlin Fluorescent Highlighter Yellow","variant_label":"Single","brand":"Camlin","mrp_rupees":25,"sort_order":5},
  {"sku_code":"STKY-NT-100","category_slug":"stationery","name":"Sticky Notes 3x3 Neon Pad","variant_label":"100 Sheets","brand":"Oddy","mrp_rupees":40,"sort_order":6},
  {"sku_code":"A4PR-SH-50","category_slug":"stationery","name":"JK Copier A4 Printer Paper","variant_label":"50 Sheets","brand":"JK Paper","mrp_rupees":55,"sort_order":7},
  {"sku_code":"FEVS-GL-15G","category_slug":"stationery","name":"Fevistik Glue Stick","variant_label":"15g","brand":"Pidilite","mrp_rupees":40,"sort_order":8},

  {"sku_code":"COLG-TP-100G","category_slug":"daily-essentials","name":"Colgate Strong Teeth Toothpaste","variant_label":"100g","brand":"Colgate","mrp_rupees":65,"sort_order":1},
  {"sku_code":"ORLB-TB-1PK","category_slug":"daily-essentials","name":"Oral-B Sensitive Soft Toothbrush","variant_label":"Single","brand":"Oral-B","mrp_rupees":35,"sort_order":2},
  {"sku_code":"DETL-SP-75G","category_slug":"daily-essentials","name":"Dettol Original Soap Bar","variant_label":"75g","brand":"Dettol","mrp_rupees":40,"sort_order":3},
  {"sku_code":"DTOL-HW-200ML","category_slug":"daily-essentials","name":"Dettol Handwash Pump Original","variant_label":"200ml","brand":"Dettol","mrp_rupees":99,"sort_order":4},
  {"sku_code":"ORGM-TS-100","category_slug":"daily-essentials","name":"Origami Face Tissue Box","variant_label":"100 Pulls","brand":"Origami","mrp_rupees":85,"sort_order":5},
  {"sku_code":"DURC-AA-4PK","category_slug":"daily-essentials","name":"Duracell Ultra AA Batteries","variant_label":"Pack of 4","brand":"Duracell","mrp_rupees":120,"sort_order":6},
  {"sku_code":"HDNS-SH-180ML","category_slug":"daily-essentials","name":"Head & Shoulders Cool Menthol","variant_label":"180ml","brand":"H&S","mrp_rupees":185,"sort_order":7},
  {"sku_code":"NIVA-LB-4.8G","category_slug":"daily-essentials","name":"Nivea Original Care Lip Balm","variant_label":"4.8g","brand":"Nivea","mrp_rupees":140,"sort_order":8}
]'::jsonb) AS r(
  sku_code text,
  category_slug text,
  name text,
  variant_label text,
  brand text,
  mrp_rupees numeric,
  sort_order int
)
JOIN public.categories c ON c.slug = r.category_slug
ON CONFLICT (sku_code) DO UPDATE SET
  category_id   = EXCLUDED.category_id,
  name          = EXCLUDED.name,
  variant_label = EXCLUDED.variant_label,
  brand         = EXCLUDED.brand,
  mrp_paise     = EXCLUDED.mrp_paise,
  sort_order    = EXCLUDED.sort_order,
  updated_at    = now();

-- Seed 7 days of upcoming IST slots immediately
SELECT public.ensure_upcoming_slots(7);
