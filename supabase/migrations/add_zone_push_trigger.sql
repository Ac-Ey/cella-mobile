-- Last known student location, plus a webhook when a campus zone is
-- created or its circle/risk changes. Apply in the Supabase SQL editor.
--
-- The trigger reads the service role key from Vault. Store it once
-- (do not commit the key):
--   select vault.create_secret('<service-role-key>', 'service_role_key');
--
-- Then deploy supabase/functions/notify-zone-students.

create extension if not exists pg_net;
create extension if not exists supabase_vault;

alter table public.profiles
  add column if not exists last_lat double precision,
  add column if not exists last_lng double precision,
  add column if not exists last_location_at timestamptz;

create or replace function public.notify_zone_students()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  service_key text;
begin
  select decrypted_secret
    into service_key
  from vault.decrypted_secrets
  where name = 'service_role_key'
  limit 1;

  if service_key is null or btrim(service_key) = '' then
    raise warning 'notify_zone_students: vault secret service_role_key is not set';
    return new;
  end if;

  perform net.http_post(
    url := 'https://vgtuzzhtajkqsuweebtr.supabase.co/functions/v1/notify-zone-students',
    headers := jsonb_build_object(
      'Content-Type', 'application/json',
      'Authorization', 'Bearer ' || service_key
    ),
    body := jsonb_build_object(
      'type', tg_op,
      'table', tg_table_name,
      'schema', tg_table_schema,
      'record', to_jsonb(new)
    )
  );

  return new;
exception
  when others then
    raise warning 'notify_zone_students: %', sqlerrm;
    return new;
end;
$$;

drop trigger if exists campus_zones_notify_students on public.campus_zones;

create trigger campus_zones_notify_students
after insert or update of center_lat, center_lng, radius, risk_level
on public.campus_zones
for each row
execute function public.notify_zone_students();
