-- BB-95: Biryani Shop Dashboard Phase 2 schema (admin-only private workspace)
-- Adds Handi Yield & Wastage, Daily Cash Box Close, Packaging & LPG Stock,
-- Shop Settings (Profit Goal + GST Watch), Swiggy/Zomato Payouts, and Chennai Compliance.
-- Zero dummy/demo rows.

create table if not exists public.shop_handi_logs (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  log_date date not null default current_date,
  item_name text not null default 'Chicken Biryani',
  handis_cooked numeric(6,2) not null default 1 check (handis_cooked > 0),
  target_plates_per_handi integer not null default 40 check (target_plates_per_handi > 0),
  plates_sold integer not null default 0 check (plates_sold >= 0),
  plates_wasted integer not null default 0 check (plates_wasted >= 0),
  est_cost_per_plate numeric(10,2) not null default 0 check (est_cost_per_plate >= 0),
  notes text,
  created_at timestamptz not null default now(),
  deleted_at timestamptz
);

create table if not exists public.shop_cash_closes (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  close_date date not null default current_date,
  opening_float numeric(12,2) not null default 0 check (opening_float >= 0),
  cash_sales numeric(12,2) not null default 0 check (cash_sales >= 0),
  cash_purchases numeric(12,2) not null default 0 check (cash_purchases >= 0),
  other_cash_out numeric(12,2) not null default 0 check (other_cash_out >= 0),
  expected_cash numeric(12,2) not null default 0,
  actual_counted numeric(12,2) not null default 0 check (actual_counted >= 0),
  variance numeric(12,2) not null default 0,
  notes text,
  created_at timestamptz not null default now(),
  deleted_at timestamptz
);

create table if not exists public.shop_stock_items (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  item_name text not null,
  unit text not null default 'pcs',
  current_qty numeric(12,2) not null default 0 check (current_qty >= 0),
  min_threshold numeric(12,2) not null default 10 check (min_threshold >= 0),
  notes text,
  updated_at timestamptz not null default now(),
  deleted_at timestamptz
);

create table if not exists public.shop_settings (
  user_id uuid primary key references auth.users(id) on delete cascade,
  shop_goal_name text not null default 'Small Shop Upgrade Fund',
  shop_goal_target numeric(12,2) not null default 150000 check (shop_goal_target >= 0),
  shop_goal_starting_saved numeric(12,2) not null default 0 check (shop_goal_starting_saved >= 0),
  gst_threshold_limit numeric(12,2) not null default 2000000 check (gst_threshold_limit > 0),
  updated_at timestamptz not null default now()
);

create table if not exists public.shop_aggregator_payouts (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  platform text not null check (platform in ('Swiggy', 'Zomato', 'Other')),
  period_start date not null,
  period_end date not null,
  gross_sales numeric(12,2) not null default 0 check (gross_sales >= 0),
  commission_and_gst numeric(12,2) not null default 0 check (commission_and_gst >= 0),
  discounts_and_ads numeric(12,2) not null default 0 check (discounts_and_ads >= 0),
  penalties_and_tds numeric(12,2) not null default 0 check (penalties_and_tds >= 0),
  net_payout numeric(12,2) not null default 0,
  deduction_pct numeric(6,2) not null default 0,
  payout_received boolean not null default false,
  dispute_deadline date,
  notes text,
  created_at timestamptz not null default now(),
  deleted_at timestamptz
);

create table if not exists public.shop_compliance_items (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  title text not null,
  category text not null default 'License' check (category in ('FSSAI', 'GCC License', 'Rent / Permit', 'GST / Tax', 'License', 'Other')),
  status text not null default 'pending' check (status in ('active', 'pending', 'expiring_soon', 'expired')),
  due_date date,
  reference_no text,
  notes text,
  updated_at timestamptz not null default now(),
  deleted_at timestamptz
);

-- Indexes
create index if not exists idx_shop_handi_logs_user_date
  on public.shop_handi_logs (user_id, log_date desc)
  where deleted_at is null;

create index if not exists idx_shop_cash_closes_user_date
  on public.shop_cash_closes (user_id, close_date desc)
  where deleted_at is null;

create index if not exists idx_shop_stock_items_user_name
  on public.shop_stock_items (user_id, lower(item_name))
  where deleted_at is null;

create index if not exists idx_shop_aggregator_payouts_user_period
  on public.shop_aggregator_payouts (user_id, period_end desc)
  where deleted_at is null;

create index if not exists idx_shop_compliance_items_user_due
  on public.shop_compliance_items (user_id, due_date asc nulls last)
  where deleted_at is null;

-- Enable Row Level Security
alter table public.shop_handi_logs enable row level security;
alter table public.shop_cash_closes enable row level security;
alter table public.shop_stock_items enable row level security;
alter table public.shop_settings enable row level security;
alter table public.shop_aggregator_payouts enable row level security;
alter table public.shop_compliance_items enable row level security;

-- RLS policies for shop_handi_logs
drop policy if exists "shop_handi_logs_select_own" on public.shop_handi_logs;
create policy "shop_handi_logs_select_own" on public.shop_handi_logs
  for select to authenticated
  using ((select auth.uid()) = user_id);

drop policy if exists "shop_handi_logs_insert_own" on public.shop_handi_logs;
create policy "shop_handi_logs_insert_own" on public.shop_handi_logs
  for insert to authenticated
  with check ((select auth.uid()) = user_id);

drop policy if exists "shop_handi_logs_update_own" on public.shop_handi_logs;
create policy "shop_handi_logs_update_own" on public.shop_handi_logs
  for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

drop policy if exists "shop_handi_logs_delete_own" on public.shop_handi_logs;
create policy "shop_handi_logs_delete_own" on public.shop_handi_logs
  for delete to authenticated
  using ((select auth.uid()) = user_id);

-- RLS policies for shop_cash_closes
drop policy if exists "shop_cash_closes_select_own" on public.shop_cash_closes;
create policy "shop_cash_closes_select_own" on public.shop_cash_closes
  for select to authenticated
  using ((select auth.uid()) = user_id);

drop policy if exists "shop_cash_closes_insert_own" on public.shop_cash_closes;
create policy "shop_cash_closes_insert_own" on public.shop_cash_closes
  for insert to authenticated
  with check ((select auth.uid()) = user_id);

drop policy if exists "shop_cash_closes_update_own" on public.shop_cash_closes;
create policy "shop_cash_closes_update_own" on public.shop_cash_closes
  for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

drop policy if exists "shop_cash_closes_delete_own" on public.shop_cash_closes;
create policy "shop_cash_closes_delete_own" on public.shop_cash_closes
  for delete to authenticated
  using ((select auth.uid()) = user_id);

-- RLS policies for shop_stock_items
drop policy if exists "shop_stock_items_select_own" on public.shop_stock_items;
create policy "shop_stock_items_select_own" on public.shop_stock_items
  for select to authenticated
  using ((select auth.uid()) = user_id);

drop policy if exists "shop_stock_items_insert_own" on public.shop_stock_items;
create policy "shop_stock_items_insert_own" on public.shop_stock_items
  for insert to authenticated
  with check ((select auth.uid()) = user_id);

drop policy if exists "shop_stock_items_update_own" on public.shop_stock_items;
create policy "shop_stock_items_update_own" on public.shop_stock_items
  for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

drop policy if exists "shop_stock_items_delete_own" on public.shop_stock_items;
create policy "shop_stock_items_delete_own" on public.shop_stock_items
  for delete to authenticated
  using ((select auth.uid()) = user_id);

-- RLS policies for shop_settings
drop policy if exists "shop_settings_select_own" on public.shop_settings;
create policy "shop_settings_select_own" on public.shop_settings
  for select to authenticated
  using ((select auth.uid()) = user_id);

drop policy if exists "shop_settings_insert_own" on public.shop_settings;
create policy "shop_settings_insert_own" on public.shop_settings
  for insert to authenticated
  with check ((select auth.uid()) = user_id);

drop policy if exists "shop_settings_update_own" on public.shop_settings;
create policy "shop_settings_update_own" on public.shop_settings
  for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

drop policy if exists "shop_settings_delete_own" on public.shop_settings;
create policy "shop_settings_delete_own" on public.shop_settings
  for delete to authenticated
  using ((select auth.uid()) = user_id);

-- RLS policies for shop_aggregator_payouts
drop policy if exists "shop_aggregator_payouts_select_own" on public.shop_aggregator_payouts;
create policy "shop_aggregator_payouts_select_own" on public.shop_aggregator_payouts
  for select to authenticated
  using ((select auth.uid()) = user_id);

drop policy if exists "shop_aggregator_payouts_insert_own" on public.shop_aggregator_payouts;
create policy "shop_aggregator_payouts_insert_own" on public.shop_aggregator_payouts
  for insert to authenticated
  with check ((select auth.uid()) = user_id);

drop policy if exists "shop_aggregator_payouts_update_own" on public.shop_aggregator_payouts;
create policy "shop_aggregator_payouts_update_own" on public.shop_aggregator_payouts
  for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

drop policy if exists "shop_aggregator_payouts_delete_own" on public.shop_aggregator_payouts;
create policy "shop_aggregator_payouts_delete_own" on public.shop_aggregator_payouts
  for delete to authenticated
  using ((select auth.uid()) = user_id);

-- RLS policies for shop_compliance_items
drop policy if exists "shop_compliance_items_select_own" on public.shop_compliance_items;
create policy "shop_compliance_items_select_own" on public.shop_compliance_items
  for select to authenticated
  using ((select auth.uid()) = user_id);

drop policy if exists "shop_compliance_items_insert_own" on public.shop_compliance_items;
create policy "shop_compliance_items_insert_own" on public.shop_compliance_items
  for insert to authenticated
  with check ((select auth.uid()) = user_id);

drop policy if exists "shop_compliance_items_update_own" on public.shop_compliance_items;
create policy "shop_compliance_items_update_own" on public.shop_compliance_items
  for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

drop policy if exists "shop_compliance_items_delete_own" on public.shop_compliance_items;
create policy "shop_compliance_items_delete_own" on public.shop_compliance_items
  for delete to authenticated
  using ((select auth.uid()) = user_id);
