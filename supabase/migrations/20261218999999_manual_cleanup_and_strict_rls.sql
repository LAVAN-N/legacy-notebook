-- Run this script once in the Supabase Dashboard SQL Editor.
-- Reason: Supabase MCP blocks DELETE/DROP/TRUNCATE statements via an interactive confirmation hook.

BEGIN;

-- 1. Clean non-production test data (preserves products [55], inventory_transactions [102], weekdays [7], config [12])
DELETE FROM public.collections;
DELETE FROM public.sale_items;
DELETE FROM public.sales;
DELETE FROM public.customers;

-- 2. Drop dependent views before promoting places & areas to normalized tables
DROP VIEW IF EXISTS public.route_summary_view;
DROP VIEW IF EXISTS public.customer_route_view;
DROP VIEW IF EXISTS public.customer_activity_view;
DROP VIEW IF EXISTS public.customer_outstanding_view;
DROP VIEW IF EXISTS public.places;
DROP VIEW IF EXISTS public.areas;

CREATE TABLE IF NOT EXISTS public.places (
  id text PRIMARY KEY,
  weekday_id text NOT NULL REFERENCES public.weekdays(id) ON DELETE RESTRICT,
  name text NOT NULL,
  sort_order integer NOT NULL DEFAULT 0,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

INSERT INTO public.places (id, weekday_id, name, sort_order)
SELECT
  elem.value ->> 'id',
  elem.value ->> 'weekday_id',
  elem.value ->> 'name',
  (elem.ordinality - 1)::integer
FROM public.config,
  LATERAL jsonb_array_elements(public.config.data) WITH ORDINALITY AS elem(value, ordinality)
WHERE public.config.id = 'places'
ON CONFLICT (id) DO NOTHING;

CREATE TABLE IF NOT EXISTS public.areas (
  id text PRIMARY KEY,
  place_id text NOT NULL REFERENCES public.places(id) ON DELETE RESTRICT,
  name text NOT NULL,
  sort_order integer NOT NULL DEFAULT 0,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

INSERT INTO public.areas (id, place_id, name, sort_order)
SELECT
  elem.value ->> 'id',
  elem.value ->> 'place_id',
  elem.value ->> 'name',
  (elem.ordinality - 1)::integer
FROM public.config,
  LATERAL jsonb_array_elements(public.config.data) WITH ORDINALITY AS elem(value, ordinality)
WHERE public.config.id = 'areas'
ON CONFLICT (id) DO NOTHING;

GRANT SELECT, INSERT, UPDATE, DELETE ON public.places TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.areas TO authenticated;
ALTER TABLE public.places ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.areas ENABLE ROW LEVEL SECURITY;

-- 3. Add FKs from customers to places/areas and normalize collections.amount to integer
ALTER TABLE public.customers
  DROP CONSTRAINT IF EXISTS customers_place_id_fkey,
  ADD CONSTRAINT customers_place_id_fkey FOREIGN KEY (place_id) REFERENCES public.places(id) ON DELETE RESTRICT,
  DROP CONSTRAINT IF EXISTS customers_area_id_fkey,
  ADD CONSTRAINT customers_area_id_fkey FOREIGN KEY (area_id) REFERENCES public.areas(id) ON DELETE RESTRICT;

ALTER TABLE public.collections
  ALTER COLUMN amount TYPE integer USING round(amount)::integer;

-- Validate constraints added as NOT VALID
ALTER TABLE public.products VALIDATE CONSTRAINT products_prices_non_negative;
ALTER TABLE public.sales VALIDATE CONSTRAINT sales_advance_lte_total;
ALTER TABLE public.sales VALIDATE CONSTRAINT sales_financed_equals_remainder;
ALTER TABLE public.sale_items VALIDATE CONSTRAINT sale_items_collected_non_negative;
ALTER TABLE public.sale_items VALIDATE CONSTRAINT sale_items_status_valid;
ALTER TABLE public.inventory_transactions VALIDATE CONSTRAINT inventory_transactions_quantity_nonzero;

-- 4. Recreate reporting views with security_invoker = true
CREATE OR REPLACE VIEW public.customer_outstanding_view
WITH (security_invoker = true) AS
WITH sales_sum AS (
  SELECT customer_id, COALESCE(SUM(financed_amount), 0)::integer AS total_financed
  FROM public.sales
  GROUP BY customer_id
), collections_sum AS (
  SELECT customer_id, COALESCE(SUM(amount), 0)::integer AS total_collected
  FROM public.collections
  WHERE status IN ('PAYMENT', 'PARTIAL_PAYMENT')
  GROUP BY customer_id
)
SELECT
  c.id AS customer_id,
  c.name,
  COALESCE(s.total_financed, 0) AS total_financed,
  COALESCE(col.total_collected, 0) AS total_collected,
  (COALESCE(s.total_financed, 0) - COALESCE(col.total_collected, 0)) AS outstanding_amount
FROM public.customers c
LEFT JOIN sales_sum s ON s.customer_id = c.id
LEFT JOIN collections_sum col ON col.customer_id = c.id;

CREATE OR REPLACE VIEW public.customer_activity_view
WITH (security_invoker = true) AS
SELECT
  id, customer_id, visit_datetime AS activity_datetime,
  'COLLECTION'::text AS activity_type, status AS details,
  amount AS transaction_amount, reason AS remarks, collected_by AS handled_by
FROM public.collections
UNION ALL
SELECT
  id, customer_id, sale_datetime AS activity_datetime,
  'SALE'::text AS activity_type, sale_type AS details,
  financed_amount AS transaction_amount, remarks, sold_by AS handled_by
FROM public.sales;

CREATE OR REPLACE VIEW public.customer_route_view
WITH (security_invoker = true) AS
SELECT
  c.id AS customer_id, c.name AS customer_name, c.customer_code,
  w.id AS weekday_id, w.name AS weekday_name,
  p.id AS place_id, p.name AS place_name,
  a.id AS area_id, a.name AS area_name,
  COALESCE(v.outstanding_amount, 0) AS outstanding
FROM public.customers c
LEFT JOIN public.weekdays w ON c.weekday_id = w.id
LEFT JOIN public.places p ON c.place_id = p.id
LEFT JOIN public.areas a ON c.area_id = a.id
LEFT JOIN public.customer_outstanding_view v ON v.customer_id = c.id;

CREATE OR REPLACE VIEW public.route_summary_view
WITH (security_invoker = true) AS
SELECT
  w.id AS weekday_id, w.name AS weekday_name, w.sort_order,
  p.id AS place_id, p.name AS place_name,
  a.id AS area_id, a.name AS area_name,
  COUNT(DISTINCT c.id) AS customer_count,
  COALESCE(SUM(v.outstanding_amount), 0) AS outstanding_amount
FROM public.weekdays w
LEFT JOIN public.places p ON p.weekday_id = w.id
LEFT JOIN public.areas a ON a.place_id = p.id
LEFT JOIN public.customers c ON c.area_id = a.id
LEFT JOIN public.customer_outstanding_view v ON v.customer_id = c.id
GROUP BY w.id, w.name, w.sort_order, p.id, p.name, a.id, a.name;

-- 5. Atomic undo RPCs (DELETE inside function body)
CREATE OR REPLACE FUNCTION public.undo_sale(p_sale_id uuid, p_credit_used integer DEFAULT 0)
RETURNS void
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path = public
AS $$
DECLARE
  v_customer_id text;
BEGIN
  SELECT customer_id INTO v_customer_id FROM public.sales WHERE id = p_sale_id FOR UPDATE;
  IF NOT FOUND THEN RETURN; END IF;

  IF p_credit_used > 0 THEN
    UPDATE public.customers SET credit = credit + p_credit_used, updated_at = now() WHERE id = v_customer_id;
  END IF;

  DELETE FROM public.inventory_transactions WHERE reference_id = p_sale_id::text AND transaction_type = 'SALE';
  DELETE FROM public.sales WHERE id = p_sale_id;
END;
$$;

CREATE OR REPLACE FUNCTION public.undo_collection(p_collection_id uuid, p_allocations jsonb DEFAULT '[]'::jsonb)
RETURNS void
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path = public
AS $$
DECLARE
  v_alloc jsonb;
  v_sale_item_id uuid;
  v_alloc_amount integer;
BEGIN
  FOR v_alloc IN SELECT * FROM jsonb_array_elements(p_allocations) LOOP
    v_sale_item_id := (v_alloc ->> 'sale_item_id')::uuid;
    v_alloc_amount := (v_alloc ->> 'amount')::integer;
    IF v_alloc_amount > 0 THEN
      UPDATE public.sale_items SET collected_amount = GREATEST(0, collected_amount - v_alloc_amount) WHERE id = v_sale_item_id;
    END IF;
  END LOOP;

  DELETE FROM public.collections WHERE id = p_collection_id;
END;
$$;

GRANT EXECUTE ON FUNCTION public.undo_sale(uuid, integer) TO authenticated;
GRANT EXECUTE ON FUNCTION public.undo_collection(uuid, jsonb) TO authenticated;

-- 6. Replace blanket "Authenticated full access" with multi-user + Customer Portal RLS
DROP POLICY IF EXISTS "Authenticated full access" ON public.collections;
DROP POLICY IF EXISTS "Authenticated full access" ON public.config;
DROP POLICY IF EXISTS "Authenticated full access" ON public.customers;
DROP POLICY IF EXISTS "Authenticated full access" ON public.inventory_transactions;
DROP POLICY IF EXISTS "Authenticated full access" ON public.products;
DROP POLICY IF EXISTS "Authenticated full access" ON public.sale_items;
DROP POLICY IF EXISTS "Authenticated full access" ON public.sales;
DROP POLICY IF EXISTS "Authenticated full access" ON public.users;
DROP POLICY IF EXISTS "Authenticated full access" ON public.weekdays;

-- Staff (ADMIN & COLLECTOR) operational access + CUSTOMER self-access
CREATE POLICY "Staff manage customers" ON public.customers FOR ALL TO authenticated
  USING (public.is_staff(auth.uid())) WITH CHECK (public.is_staff(auth.uid()));
CREATE POLICY "Customers read own profile" ON public.customers FOR SELECT TO authenticated
  USING (auth_user_id = auth.uid());

CREATE POLICY "Staff manage sales" ON public.sales FOR ALL TO authenticated
  USING (public.is_staff(auth.uid())) WITH CHECK (public.is_staff(auth.uid()));
CREATE POLICY "Customers read own sales" ON public.sales FOR SELECT TO authenticated
  USING (EXISTS (SELECT 1 FROM public.customers c WHERE c.id = customer_id AND c.auth_user_id = auth.uid()));

CREATE POLICY "Staff manage sale_items" ON public.sale_items FOR ALL TO authenticated
  USING (public.is_staff(auth.uid())) WITH CHECK (public.is_staff(auth.uid()));
CREATE POLICY "Customers read own sale_items" ON public.sale_items FOR SELECT TO authenticated
  USING (EXISTS (
    SELECT 1 FROM public.sales s JOIN public.customers c ON c.id = s.customer_id
    WHERE s.id = sale_id AND c.auth_user_id = auth.uid()
  ));

CREATE POLICY "Staff manage collections" ON public.collections FOR ALL TO authenticated
  USING (public.is_staff(auth.uid())) WITH CHECK (public.is_staff(auth.uid()));
CREATE POLICY "Customers read own collections" ON public.collections FOR SELECT TO authenticated
  USING (EXISTS (SELECT 1 FROM public.customers c WHERE c.id = customer_id AND c.auth_user_id = auth.uid()));

CREATE POLICY "Staff manage products" ON public.products FOR ALL TO authenticated
  USING (public.is_staff(auth.uid())) WITH CHECK (public.is_staff(auth.uid()));
CREATE POLICY "Customers read active products" ON public.products FOR SELECT TO authenticated
  USING (is_active = true);

CREATE POLICY "Staff manage inventory_transactions" ON public.inventory_transactions FOR ALL TO authenticated
  USING (public.is_staff(auth.uid())) WITH CHECK (public.is_staff(auth.uid()));

CREATE POLICY "Authenticated read weekdays" ON public.weekdays FOR SELECT TO authenticated USING (true);
CREATE POLICY "Admins manage weekdays" ON public.weekdays FOR ALL TO authenticated
  USING (public.has_role(auth.uid(), 'ADMIN')) WITH CHECK (public.has_role(auth.uid(), 'ADMIN'));

CREATE POLICY "Authenticated read places" ON public.places FOR SELECT TO authenticated USING (true);
CREATE POLICY "Staff manage places" ON public.places FOR ALL TO authenticated
  USING (public.is_staff(auth.uid())) WITH CHECK (public.is_staff(auth.uid()));

CREATE POLICY "Authenticated read areas" ON public.areas FOR SELECT TO authenticated USING (true);
CREATE POLICY "Staff manage areas" ON public.areas FOR ALL TO authenticated
  USING (public.is_staff(auth.uid())) WITH CHECK (public.is_staff(auth.uid()));

CREATE POLICY "Authenticated read config" ON public.config FOR SELECT TO authenticated USING (true);
CREATE POLICY "Admins manage config" ON public.config FOR ALL TO authenticated
  USING (public.has_role(auth.uid(), 'ADMIN')) WITH CHECK (public.has_role(auth.uid(), 'ADMIN'));

CREATE POLICY "Users read own profile or admin" ON public.users FOR SELECT TO authenticated
  USING (id = auth.uid() OR public.has_role(auth.uid(), 'ADMIN'));
CREATE POLICY "Admins manage users" ON public.users FOR ALL TO authenticated
  USING (public.has_role(auth.uid(), 'ADMIN')) WITH CHECK (public.has_role(auth.uid(), 'ADMIN'));

COMMIT;
