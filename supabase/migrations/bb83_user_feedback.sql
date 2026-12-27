-- BB-83: 1-click user feedback (Telegram, ChatGPT, Dashboard)
-- Note: there is no public.users table; the admin flag lives on public.telegram_links.is_admin.
create table if not exists public.user_feedback (
  id uuid primary key default gen_random_uuid(),
  user_id uuid references auth.users(id) on delete set null,
  source text not null check (source in ('telegram', 'chatgpt', 'dashboard')),
  kind text not null check (kind in ('idea', 'friction', 'bug')),
  message text check (message is null or char_length(message) <= 2000),
  context jsonb default '{}'::jsonb,
  created_at timestamptz not null default now()
);

create index if not exists user_feedback_user_id_idx on public.user_feedback (user_id);
create index if not exists user_feedback_created_at_idx on public.user_feedback (created_at desc);

alter table public.user_feedback enable row level security;

revoke all on public.user_feedback from anon, authenticated;
grant select, insert on public.user_feedback to authenticated;
grant all on public.user_feedback to service_role;

drop policy if exists user_feedback_insert_own on public.user_feedback;
create policy user_feedback_insert_own on public.user_feedback
  for insert to authenticated
  with check (user_id is not null and user_id = (select auth.uid()));

drop policy if exists user_feedback_select_own_or_admin on public.user_feedback;
create policy user_feedback_select_own_or_admin on public.user_feedback
  for select to authenticated
  using (
    user_id = (select auth.uid())
    or exists (
      select 1 from public.telegram_links tl
      where tl.user_id = (select auth.uid()) and tl.is_admin = true
    )
  );

-- Telegram: allow a short-lived "waiting for an optional feedback note" pending action.
alter table public.telegram_pending_actions drop constraint if exists telegram_pending_actions_kind_check;
alter table public.telegram_pending_actions add constraint telegram_pending_actions_kind_check
  check (kind = any (array['add_account'::text, 'set_cycle'::text, 'rename_loan'::text, 'add_savings'::text, 'rename_savings'::text, 'set_savings_date'::text, 'add_recurring'::text, 'add_reminder'::text, 'delete_account'::text, 'negative_balance_guard'::text, 'set_balance'::text, 'set_review_schedule'::text, 'pause_review_schedule'::text, 'resume_review_schedule'::text, 'awaiting_review_time'::text, 'feedback_note'::text]));
