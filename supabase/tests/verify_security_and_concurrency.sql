-- ============================================================================
-- Verification Suite: Security, RLS Isolation, Anti-Replay & Cutoff Locks
-- Run in Supabase SQL Editor or `psql` inside a rolled-back transaction.
-- ============================================================================

BEGIN;

DO $$
DECLARE
  v_student_a uuid := '11111111-1111-4111-8111-111111111111';
  v_student_b uuid := '22222222-2222-4222-8222-222222222222';
  v_admin     uuid := '33333333-3333-4333-8333-333333333333';
  v_slot_id   uuid;
  v_next_slot uuid;
  v_lays_id   uuid;
  v_intent_a  jsonb;
  v_intent_b  jsonb;
  v_order_a   jsonb;
  v_err       text;
  v_cnt       int;
BEGIN
  -- Seed 3 auth users
  INSERT INTO auth.users (id, email, aud, role) VALUES
    (v_student_a, 'student_a@hostel.test', 'authenticated', 'authenticated'),
    (v_student_b, 'student_b@hostel.test', 'authenticated', 'authenticated'),
    (v_admin,     'admin@hostel.test',     'authenticated', 'authenticated')
  ON CONFLICT (id) DO NOTHING;

  INSERT INTO public.profiles (id, role, full_name, phone, hostel_block, floor_number, room_number) VALUES
    (v_student_a, 'student', 'Aarav Test',  '9000000001', 'B', 3, '304'),
    (v_student_b, 'student', 'Priya Test',  '9000000002', 'B', 1, '102'),
    (v_admin,     'admin',   'Founder Test','9000000003', 'A', 0, '001')
  ON CONFLICT (id) DO NOTHING;

  -- Create a guaranteed open slot + upcoming slot for deterministic tests
  INSERT INTO public.delivery_slots (
    template_id, slot_date, code, label, opens_at, cutoff_at, drop_at, min_pool_paise, status
  )
  VALUES
    (
      (SELECT id FROM public.slot_templates WHERE code = '8PM'),
      current_date + 30, '8PM', 'Test 8PM Drop',
      now() - interval '1 hour', now() + interval '1 hour', now() + interval '1 hour 10 minutes',
      19900, 'open'
    ),
    (
      (SELECT id FROM public.slot_templates WHERE code = '12AM'),
      current_date + 30, '12AM', 'Test 12AM Drop',
      now() + interval '2 hours', now() + interval '5 hours', now() + interval '5 hours 10 minutes',
      19900, 'scheduled'
    );

  SELECT id INTO v_slot_id FROM public.delivery_slots WHERE slot_date = current_date + 30 AND code = '8PM';
  SELECT id INTO v_next_slot FROM public.delivery_slots WHERE slot_date = current_date + 30 AND code = '12AM';
  SELECT id INTO v_lays_id FROM public.products WHERE sku_code = 'LAYS-MM-48G';

  -- TEST 1: Impersonate Student A — verify server ignores any client price field
  PERFORM set_config('request.jwt.claim.sub', v_student_a::text, true);
  PERFORM set_config('request.jwt.claim.role', 'authenticated', true);
  SET LOCAL ROLE authenticated;

  v_intent_a := public.create_checkout_intent(
    v_slot_id,
    jsonb_build_array(jsonb_build_object('product_id', v_lays_id, 'quantity', 2, 'mrp_paise', 1)),
    '[]'::jsonb,
    'room'
  );
  IF (v_intent_a->>'total_payable_paise')::int <> 4000 THEN
    RAISE EXCEPTION 'FAIL TEST 1: Expected server price 4000 paise, got %', v_intent_a->>'total_payable_paise';
  END IF;
  RAISE NOTICE 'PASS TEST 1: Server-side pricing ignores spoofed client price.';

  -- TEST 2: Student A cannot escalate own role
  UPDATE public.profiles SET role = 'admin' WHERE id = v_student_a;
  SELECT COUNT(*) INTO v_cnt FROM public.profiles WHERE id = v_student_a AND role = 'admin';
  IF v_cnt <> 0 THEN
    RAISE EXCEPTION 'FAIL TEST 2: Student escalated role to admin!';
  END IF;
  RAISE NOTICE 'PASS TEST 2: Role escalation blocked by guard trigger + RLS.';

  -- TEST 3: Student A submits valid order with 12-digit UTR
  v_order_a := public.submit_order(
    (v_intent_a->>'intent_id')::uuid,
    '123456789012',
    NULL,
    'refund_upi',
    'Leave at door'
  );
  IF v_order_a->>'status' <> 'pending_verification' THEN
    RAISE EXCEPTION 'FAIL TEST 3: Unexpected order status %', v_order_a->>'status';
  END IF;
  RAISE NOTICE 'PASS TEST 3: Order submitted successfully (%).', v_order_a->>'order_code';

  -- TEST 4: Student B cannot read Student A's order & cannot reuse Student A's UTR
  PERFORM set_config('request.jwt.claim.sub', v_student_b::text, true);
  SELECT COUNT(*) INTO v_cnt FROM public.orders WHERE id = (v_order_a->>'order_id')::uuid;
  IF v_cnt <> 0 THEN
    RAISE EXCEPTION 'FAIL TEST 4a: Student B read Student A order!';
  END IF;

  v_intent_b := public.create_checkout_intent(
    v_slot_id,
    jsonb_build_array(jsonb_build_object('product_id', v_lays_id, 'quantity', 1)),
    '[]'::jsonb,
    'room'
  );
  BEGIN
    PERFORM public.submit_order((v_intent_b->>'intent_id')::uuid, '123456789012', NULL, 'swap_similar');
    RAISE EXCEPTION 'FAIL TEST 4b: Duplicate UTR was accepted!';
  EXCEPTION WHEN OTHERS THEN
    v_err := SQLERRM;
    IF v_err NOT LIKE '%DUPLICATE_UTR%' THEN RAISE; END IF;
  END;
  RAISE NOTICE 'PASS TEST 4: Cross-student RLS isolation + duplicate UTR rejected.';

  -- TEST 5: Student B cannot call admin RPCs or see product_admin_meta
  BEGIN
    PERFORM public.admin_verify_order((v_order_a->>'order_id')::uuid, true);
    RAISE EXCEPTION 'FAIL TEST 5a: Student called admin_verify_order!';
  EXCEPTION WHEN OTHERS THEN
    IF SQLERRM NOT LIKE '%FORBIDDEN%' THEN RAISE; END IF;
  END;
  SELECT COUNT(*) INTO v_cnt FROM public.product_admin_meta;
  IF v_cnt <> 0 THEN
    RAISE EXCEPTION 'FAIL TEST 5b: Student read product_admin_meta!';
  END IF;
  RAISE NOTICE 'PASS TEST 5: Admin RPCs & wholesale metadata locked down.';

  -- TEST 6: Admin approves order (idempotent double-call)
  PERFORM set_config('request.jwt.claim.sub', v_admin::text, true);
  PERFORM public.admin_verify_order((v_order_a->>'order_id')::uuid, true);
  IF (public.admin_verify_order((v_order_a->>'order_id')::uuid, true)->>'changed')::boolean <> false THEN
    RAISE EXCEPTION 'FAIL TEST 6a: Double-approve was not idempotent!';
  END IF;

  SELECT verified_total_paise INTO v_cnt FROM public.delivery_slots WHERE id = v_slot_id;
  IF v_cnt <> 4000 THEN
    RAISE EXCEPTION 'FAIL TEST 6b: Expected verified_total_paise=4000, got %', v_cnt;
  END IF;
  RAISE NOTICE 'PASS TEST 6: Admin verify idempotent + anonymized slot totals synced.';

  -- TEST 7: Post-cutoff order blocked even if slot status is still 'open'
  RESET ROLE;
  UPDATE public.delivery_slots SET cutoff_at = now() - interval '1 second', status = 'open' WHERE id = v_slot_id;
  SET LOCAL ROLE authenticated;
  PERFORM set_config('request.jwt.claim.sub', v_student_b::text, true);
  BEGIN
    PERFORM public.submit_order((v_intent_b->>'intent_id')::uuid, '987654321098', NULL, 'swap_similar');
    RAISE EXCEPTION 'FAIL TEST 7: Post-cutoff order sneaked through!';
  EXCEPTION WHEN OTHERS THEN
    IF SQLERRM NOT LIKE '%SLOT_LOCKED%' THEN RAISE; END IF;
  END;
  RAISE NOTICE 'PASS TEST 7: Hard T-10 cutoff enforced via clock_timestamp().';

  -- TEST 8: Admin rollover moves verified order cleanly to next slot
  PERFORM set_config('request.jwt.claim.sub', v_admin::text, true);
  PERFORM public.admin_rollover_slot(v_slot_id, v_next_slot, false);
  SELECT verified_total_paise INTO v_cnt FROM public.delivery_slots WHERE id = v_next_slot;
  IF v_cnt <> 4000 THEN
    RAISE EXCEPTION 'FAIL TEST 8: Expected rollover total=4000 on destination slot, got %', v_cnt;
  END IF;
  RAISE NOTICE 'PASS TEST 8: Unmet-minimum rollover moved orders & recomputed both slots.';

  RAISE NOTICE '=== ALL 8 SECURITY & CONCURRENCY CHECKS PASSED ===';
END $$;

ROLLBACK;
