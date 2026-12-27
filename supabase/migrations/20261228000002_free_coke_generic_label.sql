-- ============================================================================
-- Migration: Remove "can" and "300ml" from free Coca-Cola order snapshot
-- Project: SabkeSath (souptqudyxgjfaapjjvu)
-- ============================================================================
-- Keeps the free gift label generic ("Coca-Cola" / "Free Gift") so no pack
-- size or "can" wording appears in Student Orders, Admin Verify, or Buy List.

DO $$
DECLARE
  v_def text;
BEGIN
  SELECT pg_get_functiondef(p.oid) INTO v_def
  FROM pg_proc p
  JOIN pg_namespace n ON n.oid = p.pronamespace
  WHERE n.nspname = 'public' AND p.proname = 'create_checkout_intent';

  v_def := replace(v_def, '''product_name_snapshot'', v_free_coke.name,', '''product_name_snapshot'', ''Coca-Cola'',');
  v_def := replace(v_def, '''variant_label_snapshot'', v_free_coke.variant_label,', '''variant_label_snapshot'', ''Free Gift'',');

  EXECUTE v_def;
END $$;
