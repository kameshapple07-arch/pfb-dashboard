-- BB-98: optional sub-category on private shop purchases
ALTER TABLE public.shop_purchases ADD COLUMN IF NOT EXISTS sub_category text;
CREATE INDEX IF NOT EXISTS idx_shop_purchases_user_cat_sub ON public.shop_purchases (user_id, category, sub_category) WHERE deleted_at IS NULL;
