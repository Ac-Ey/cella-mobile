-- Ties the welcome flow to the account instead of the device.
-- Apply this in the Supabase SQL editor.

alter table public.profiles
  add column if not exists has_seen_onboarding boolean not null default false;
