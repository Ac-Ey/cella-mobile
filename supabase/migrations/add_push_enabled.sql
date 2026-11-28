-- Lets Command Center skip devices that turned push alerts off.
-- Apply this in the Supabase SQL editor. Existing rows stay opted in.

alter table public.profiles
  add column if not exists push_enabled boolean not null default true;
