-- BB-94: Isolated Biryani Shop Dashboard schema (admin-only private workspace)
-- Never mixes shop data into personal public.transactions.

create table if not exists public.shop_purchases (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  purchase_date date not null default current_date,
  category text not null,
  merchant text not null,
  item_name text,
  quantity numeric(12,3),
  unit text,
  unit_price numeric(12,2),
  total_amount numeric(12,2) not null check (total_amount >= 0),
  paid_amount numeric(12,2) not null default 0 check (paid_amount >= 0),
  payment_status text not null default 'paid' check (payment_status in ('paid', 'pending', 'partial')),
  payment_mode text default 'UPI',
  due_date date,
  notes text,
  created_at timestamptz not null default now(),
  deleted_at timestamptz
);

create table if not exists public.shop_sales (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  sale_date date not null default current_date,
  cash_amount numeric(12,2) not null default 0 check (cash_amount >= 0),
  upi_amount numeric(12,2) not null default 0 check (upi_amount >= 0),
  online_amount numeric(12,2) not null default 0 check (online_amount >= 0),
  total_amount numeric(12,2) not null check (total_amount >= 0),
  plates_sold integer check (plates_sold is null or plates_sold >= 0),
  notes text,
  created_at timestamptz not null default now(),
  deleted_at timestamptz
);

create table if not exists public.shop_vendor_payments (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  purchase_id uuid references public.shop_purchases(id) on delete set null,
  merchant text not null,
  amount numeric(12,2) not null check (amount > 0),
  payment_mode text default 'UPI',
  paid_date date not null default current_date,
  notes text,
  created_at timestamptz not null default now()
);

-- Indexes
create index if not exists idx_shop_purchases_user_date
  on public.shop_purchases (user_id, purchase_date desc)
  where deleted_at is null;

create index if not exists idx_shop_purchases_user_merchant
  on public.shop_purchases (user_id, lower(merchant))
  where deleted_at is null;

create index if not exists idx_shop_purchases_user_status
  on public.shop_purchases (user_id, payment_status)
  where deleted_at is null;

create index if not exists idx_shop_sales_user_date
  on public.shop_sales (user_id, sale_date desc)
  where deleted_at is null;

create index if not exists idx_shop_vendor_payments_user_date
  on public.shop_vendor_payments (user_id, paid_date desc);

-- Enable Row Level Security
alter table public.shop_purchases enable row level security;
alter table public.shop_sales enable row level security;
alter table public.shop_vendor_payments enable row level security;

-- RLS policies for shop_purchases
drop policy if exists "shop_purchases_select_own" on public.shop_purchases;
create policy "shop_purchases_select_own" on public.shop_purchases
  for select to authenticated
  using ((select auth.uid()) = user_id);

drop policy if exists "shop_purchases_insert_own" on public.shop_purchases;
create policy "shop_purchases_insert_own" on public.shop_purchases
  for insert to authenticated
  with check ((select auth.uid()) = user_id);

drop policy if exists "shop_purchases_update_own" on public.shop_purchases;
create policy "shop_purchases_update_own" on public.shop_purchases
  for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

drop policy if exists "shop_purchases_delete_own" on public.shop_purchases;
create policy "shop_purchases_delete_own" on public.shop_purchases
  for delete to authenticated
  using ((select auth.uid()) = user_id);

-- RLS policies for shop_sales
drop policy if exists "shop_sales_select_own" on public.shop_sales;
create policy "shop_sales_select_own" on public.shop_sales
  for select to authenticated
  using ((select auth.uid()) = user_id);

drop policy if exists "shop_sales_insert_own" on public.shop_sales;
create policy "shop_sales_insert_own" on public.shop_sales
  for insert to authenticated
  with check ((select auth.uid()) = user_id);

drop policy if exists "shop_sales_update_own" on public.shop_sales;
create policy "shop_sales_update_own" on public.shop_sales
  for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

drop policy if exists "shop_sales_delete_own" on public.shop_sales;
create policy "shop_sales_delete_own" on public.shop_sales
  for delete to authenticated
  using ((select auth.uid()) = user_id);

-- RLS policies for shop_vendor_payments
drop policy if exists "shop_vendor_payments_select_own" on public.shop_vendor_payments;
create policy "shop_vendor_payments_select_own" on public.shop_vendor_payments
  for select to authenticated
  using ((select auth.uid()) = user_id);

drop policy if exists "shop_vendor_payments_insert_own" on public.shop_vendor_payments;
create policy "shop_vendor_payments_insert_own" on public.shop_vendor_payments
  for insert to authenticated
  with check ((select auth.uid()) = user_id);

drop policy if exists "shop_vendor_payments_update_own" on public.shop_vendor_payments;
create policy "shop_vendor_payments_update_own" on public.shop_vendor_payments
  for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

drop policy if exists "shop_vendor_payments_delete_own" on public.shop_vendor_payments;
create policy "shop_vendor_payments_delete_own" on public.shop_vendor_payments
  for delete to authenticated
  using ((select auth.uid()) = user_id);
