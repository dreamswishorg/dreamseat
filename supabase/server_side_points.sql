-- ============================================================
-- Server-side DreamPoints: customers can no longer award themselves points.
--
-- Run AFTER rewards_and_vouchers.sql. Safe to run more than once.
--
-- Before: any signed-in user could call increment_dream_points(anyone, any amount)
-- and the app itself granted points at purchase time.
-- After:  only the database grants points, at moments the customer cannot fake:
--         * 10 pts per GHS 1.00 when the MERCHANT marks the order collected
--         * 20 pts when a review is posted for the customer's own collected order
--         * referral rewards through apply_referral_code (own account only)
-- ============================================================

-- 1. The profile guard now lets TRUSTED functions change points/credit. It used to
--    block every non-staff change, including the database's own functions (it reads
--    the caller's login, which does not change inside a SECURITY DEFINER function).
CREATE OR REPLACE FUNCTION public.protect_profile_fields()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF public.auth_is_staff() OR auth.role() = 'service_role' THEN
    RETURN NEW;
  END IF;

  IF NEW.role IS DISTINCT FROM OLD.role THEN
    RAISE EXCEPTION 'Security Violation: Users cannot alter their own account role.';
  END IF;
  IF NEW.is_suspended IS DISTINCT FROM OLD.is_suspended THEN
    RAISE EXCEPTION 'Security Violation: Users cannot alter their suspension status.';
  END IF;

  -- Points and credit: only inside grant_points_internal (it raises a transaction-local flag
  -- that API callers have no way to set).
  IF coalesce(current_setting('dreameats.points_ok', true), 'off') <> 'on' THEN
    IF NEW.dream_points IS DISTINCT FROM OLD.dream_points THEN
      RAISE EXCEPTION 'Security Violation: Dream points can only be modified by system functions.';
    END IF;
    IF NEW.referral_credit IS DISTINCT FROM OLD.referral_credit THEN
      RAISE EXCEPTION 'Security Violation: Referral credit can only be modified by system functions.';
    END IF;
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_protect_profile_fields ON public.profiles;
CREATE TRIGGER trg_protect_profile_fields
  BEFORE UPDATE ON public.profiles
  FOR EACH ROW EXECUTE FUNCTION public.protect_profile_fields();

-- 2. The only way to change points: an internal helper clients cannot call.
CREATE OR REPLACE FUNCTION public.grant_points_internal(uid UUID, pts INT, credit NUMERIC DEFAULT NULL)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  PERFORM set_config('dreameats.points_ok', 'on', true);
  UPDATE public.profiles
     SET dream_points    = GREATEST(0, COALESCE(dream_points, 0) + pts),
         referral_credit = COALESCE(credit, referral_credit)
   WHERE id = uid;
  PERFORM set_config('dreameats.points_ok', 'off', true);
END;
$$;
REVOKE ALL ON FUNCTION public.grant_points_internal(UUID, INT, NUMERIC) FROM PUBLIC, anon, authenticated;

-- 3. The old open "give anyone any points" function is closed to every client.
REVOKE ALL ON FUNCTION public.increment_dream_points(UUID, INT) FROM PUBLIC, anon, authenticated;

-- 4. Spending points: own account only (same signatures the app already calls).
CREATE OR REPLACE FUNCTION public.redeem_dream_points(user_id UUID, points_to_deduct INT)
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE current_pts INT;
BEGIN
  IF auth.uid() IS NULL OR user_id IS DISTINCT FROM auth.uid() THEN
    RAISE EXCEPTION 'NOT_ALLOWED';
  END IF;
  IF points_to_deduct <= 0 THEN RETURN FALSE; END IF;
  SELECT COALESCE(dream_points, 0) INTO current_pts FROM public.profiles WHERE id = user_id FOR UPDATE;
  IF current_pts < points_to_deduct THEN RETURN FALSE; END IF;
  PERFORM public.grant_points_internal(user_id, -points_to_deduct);
  RETURN TRUE;
END;
$$;

CREATE OR REPLACE FUNCTION public.redeem_reward(points_cost INT, reward_name TEXT, discount NUMERIC)
RETURNS TEXT
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  uid UUID := auth.uid();
  current_pts INT;
  new_code TEXT;
BEGIN
  IF uid IS NULL THEN RAISE EXCEPTION 'NOT_ALLOWED'; END IF;
  IF points_cost <= 0 OR discount <= 0 THEN RAISE EXCEPTION 'INVALID_REWARD'; END IF;

  SELECT COALESCE(dream_points, 0) INTO current_pts FROM public.profiles WHERE id = uid FOR UPDATE;
  IF current_pts < points_cost THEN RAISE EXCEPTION 'INSUFFICIENT_POINTS'; END IF;
  PERFORM public.grant_points_internal(uid, -points_cost);

  LOOP
    new_code := 'DE-' || upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 8));
    EXIT WHEN NOT EXISTS (SELECT 1 FROM public.vouchers WHERE code = new_code);
  END LOOP;

  INSERT INTO public.vouchers
    (code, discount_amount, discount_type, expires_at, usage_limit, usage_count, is_active, funded_by, owner_id, source)
  VALUES
    (new_code, discount, 'fixed', NOW() + INTERVAL '30 days', 1, 0, TRUE, 'platform', uid, 'reward: ' || reward_name);
  RETURN new_code;
END;
$$;

-- 5. Referral: acts on the caller only, one use per account, rewards both sides.
CREATE OR REPLACE FUNCTION public.apply_referral_code(target_code TEXT, user_id UUID)
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  referrer UUID;
  my_credit NUMERIC;
BEGIN
  IF auth.uid() IS NULL OR user_id IS DISTINCT FROM auth.uid() THEN
    RAISE EXCEPTION 'NOT_ALLOWED';
  END IF;
  SELECT id INTO referrer FROM public.profiles WHERE upper(referral_code) = upper(trim(target_code));
  IF referrer IS NULL OR referrer = user_id THEN RETURN FALSE; END IF;
  SELECT COALESCE(referral_credit, 0) INTO my_credit FROM public.profiles WHERE id = user_id FOR UPDATE;
  IF my_credit > 0 THEN RETURN FALSE; END IF;
  PERFORM public.grant_points_internal(referrer, 100);
  PERFORM public.grant_points_internal(user_id, 50, 15.0);
  RETURN TRUE;
END;
$$;

-- 6. Purchase points: granted when the merchant marks the order collected (once).
CREATE OR REPLACE FUNCTION public.award_points_on_collect()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF NEW.status = 'collected' AND OLD.status IS DISTINCT FROM 'collected' AND NEW.price > 0 THEN
    PERFORM public.grant_points_internal(NEW.customer_id, round(NEW.price * 10)::INT);
  END IF;
  RETURN NEW;
END;
$$;
DROP TRIGGER IF EXISTS trg_award_points_on_collect ON public.orders;
CREATE TRIGGER trg_award_points_on_collect
  AFTER UPDATE OF status ON public.orders
  FOR EACH ROW EXECUTE FUNCTION public.award_points_on_collect();

-- 7. Review points: once per collected order, only for the order's own customer.
CREATE OR REPLACE FUNCTION public.award_points_on_review()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF EXISTS (SELECT 1 FROM public.orders o
              WHERE o.id = NEW.order_id AND o.customer_id = NEW.customer_id AND o.status = 'collected')
     AND (SELECT count(*) FROM public.reviews r WHERE r.order_id = NEW.order_id) = 1 THEN
    PERFORM public.grant_points_internal(NEW.customer_id, 20);
  END IF;
  RETURN NEW;
END;
$$;
DROP TRIGGER IF EXISTS trg_award_points_on_review ON public.reviews;
CREATE TRIGGER trg_award_points_on_review
  AFTER INSERT ON public.reviews
  FOR EACH ROW EXECUTE FUNCTION public.award_points_on_review();
