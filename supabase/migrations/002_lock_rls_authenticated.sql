-- 002_lock_rls_authenticated.sql
-- Locks down all public tables, views, and storage buckets to `authenticated` users only.
-- IMPORTANT: Run this in Supabase SQL Editor ONLY AFTER disabling public sign-ups
-- and deploying the app build with Login enabled.

-- 1. Revoke anonymous access on public tables & views, grant to authenticated
REVOKE ALL ON ALL TABLES IN SCHEMA public FROM anon;
REVOKE ALL ON ALL SEQUENCES IN SCHEMA public FROM anon;
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public TO authenticated;
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO authenticated;

-- 2. Drop all existing policies on public tables, enforce RLS, and allow authenticated only
DO $$
DECLARE
  pol RECORD;
  tbl RECORD;
BEGIN
  -- Drop any existing permissive/anon policies on public tables
  FOR pol IN
    SELECT schemaname, tablename, policyname
    FROM pg_policies
    WHERE schemaname = 'public'
  LOOP
    EXECUTE format('DROP POLICY IF EXISTS %I ON %I.%I', pol.policyname, pol.schemaname, pol.tablename);
  END LOOP;

  -- Enable RLS and attach authenticated-only policy to every base table in public
  FOR tbl IN
    SELECT tablename
    FROM pg_tables
    WHERE schemaname = 'public'
  LOOP
    EXECUTE format('ALTER TABLE public.%I ENABLE ROW LEVEL SECURITY', tbl.tablename);
    EXECUTE format(
      'CREATE POLICY "Authenticated full access" ON public.%I FOR ALL TO authenticated USING (true) WITH CHECK (true)',
      tbl.tablename
    );
  END LOOP;
END $$;

-- 3. Lock down Storage buckets (customer-photos, product-photos, customer-proofs)
DO $$
DECLARE
  pol RECORD;
BEGIN
  FOR pol IN
    SELECT policyname
    FROM pg_policies
    WHERE schemaname = 'storage' AND tablename = 'objects'
  LOOP
    EXECUTE format('DROP POLICY IF EXISTS %I ON storage.objects', pol.policyname);
  END LOOP;
END $$;

CREATE POLICY "Authenticated storage access"
ON storage.objects
FOR ALL
TO authenticated
USING (bucket_id IN ('customer-photos', 'product-photos', 'customer-proofs'))
WITH CHECK (bucket_id IN ('customer-photos', 'product-photos', 'customer-proofs'));

-- 4. Reload PostgREST schema cache
NOTIFY pgrst, 'reload schema';
