-- RUN ONLY after successful enrollment AND fresh MFA login.
BEGIN;
DO $$ BEGIN
 IF NOT EXISTS (SELECT 1 FROM public.admins) OR EXISTS (
  SELECT 1 FROM public.admins a WHERE NOT EXISTS (
   SELECT 1 FROM auth.mfa_factors f WHERE f.user_id=a.user_id AND f.factor_type='totp' AND f.status='verified'
  )
 ) THEN RAISE EXCEPTION 'Every admin must enroll and verify TOTP first'; END IF;
END $$;
CREATE OR REPLACE FUNCTION private.is_admin() RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO '' AS $$
 SELECT coalesce((SELECT auth.jwt()->>'aal')='aal2',false)
 AND EXISTS (SELECT 1 FROM public.admins WHERE user_id=(SELECT auth.uid()));
$$;
REVOKE EXECUTE ON FUNCTION public.rls_auto_enable() FROM PUBLIC, anon, authenticated;
NOTIFY pgrst, 'reload schema';
COMMIT;