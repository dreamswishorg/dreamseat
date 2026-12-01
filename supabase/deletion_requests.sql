-- Public web account-deletion requests (web/delete-account.html).
-- Anonymous visitors may INSERT only; they can never read rows back.
-- Admins can review and update requests.

CREATE TABLE IF NOT EXISTS public.deletion_requests (
  id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  email       TEXT NOT NULL CHECK (char_length(email) BETWEEN 5 AND 254),
  phone       TEXT NOT NULL CHECK (char_length(phone) BETWEEN 5 AND 32),
  role        TEXT NOT NULL CHECK (role IN ('customer','merchant','rider')),
  reason      TEXT CHECK (reason IS NULL OR char_length(reason) <= 1000),
  status      TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending','verified','completed','rejected')),
  created_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
  processed_at TIMESTAMPTZ
);

ALTER TABLE public.deletion_requests ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "anyone can submit deletion request" ON public.deletion_requests;
CREATE POLICY "anyone can submit deletion request"
  ON public.deletion_requests FOR INSERT
  TO anon, authenticated
  WITH CHECK (status = 'pending' AND processed_at IS NULL);

DROP POLICY IF EXISTS "admins manage deletion requests" ON public.deletion_requests;
CREATE POLICY "admins manage deletion requests"
  ON public.deletion_requests FOR ALL
  TO authenticated
  USING (auth_user_role() = 'admin')
  WITH CHECK (auth_user_role() = 'admin');

GRANT INSERT ON public.deletion_requests TO anon, authenticated;
GRANT SELECT, UPDATE ON public.deletion_requests TO authenticated;
