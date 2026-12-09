-- In-app ratings from the student app. Apply in the Supabase SQL editor.
-- Command Center operators write `admin_reply`; students can read their own rows.

create table if not exists public.app_feedback (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  user_name text,
  user_role text,
  university_id text,
  app_version text,
  platform text,
  rating integer not null check (rating between 1 and 5),
  tags text[] not null default '{}',
  comment text,
  admin_reply text,
  created_at timestamptz not null default now()
);

create index if not exists app_feedback_user_created_idx
  on public.app_feedback (user_id, created_at desc);

alter table public.app_feedback enable row level security;

drop policy if exists app_feedback_select_own on public.app_feedback;
create policy app_feedback_select_own
  on public.app_feedback
  for select
  to authenticated
  using (auth.uid() = user_id);

drop policy if exists app_feedback_insert_own on public.app_feedback;
create policy app_feedback_insert_own
  on public.app_feedback
  for insert
  to authenticated
  with check (auth.uid() = user_id);
