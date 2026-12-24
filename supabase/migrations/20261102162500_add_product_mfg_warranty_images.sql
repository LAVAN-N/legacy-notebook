-- Migration: Add image_url2, mfg_date, warranty, updated_at to products
ALTER TABLE public.products
ADD COLUMN IF NOT EXISTS image_url2 text,
ADD COLUMN IF NOT EXISTS mfg_date text DEFAULT 'JAN 2026',
ADD COLUMN IF NOT EXISTS warranty numeric DEFAULT 0,
ADD COLUMN IF NOT EXISTS updated_at timestamptz DEFAULT now();

UPDATE public.products SET mfg_date = 'JAN 2026' WHERE mfg_date IS NULL;
UPDATE public.products SET warranty = 0 WHERE warranty IS NULL;
UPDATE public.products SET updated_at = now() WHERE updated_at IS NULL;

CREATE OR REPLACE VIEW public.product_stock_view AS
 SELECT p.id AS product_id,
    p.sku,
    p.name,
    p.brand,
    p.category_id,
    p.cost_price,
    p.selling_price,
    p.mrp,
    p.minimum_stock,
    p.image_url,
    p.description,
    COALESCE(sum(
        CASE
            WHEN (it.transaction_type = 'PURCHASE'::text) THEN it.quantity
            WHEN (it.transaction_type = 'SALE'::text) THEN (- it.quantity)
            WHEN (it.transaction_type = 'ADJUSTMENT'::text) THEN it.quantity
            ELSE 0
        END), (0)::bigint) AS current_stock,
    p.image_url2,
    p.mfg_date,
    p.warranty,
    p.updated_at
   FROM (products p
     LEFT JOIN inventory_transactions it ON ((it.product_id = p.id)))
  GROUP BY p.id, p.sku, p.name, p.brand, p.category_id, p.cost_price, p.selling_price, p.mrp, p.minimum_stock, p.image_url, p.description, p.image_url2, p.mfg_date, p.warranty, p.updated_at;

GRANT SELECT ON public.product_stock_view TO anon, authenticated, service_role;
