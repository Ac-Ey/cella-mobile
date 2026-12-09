-- Staff accounts store their campus id separately from student_id.
-- Apply this in the Supabase SQL editor after create_profile_on_signup.sql.

alter table public.profiles
  add column if not exists staff_id text;

create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  meta jsonb := coalesce(new.raw_user_meta_data, '{}'::jsonb);
  email text := lower(coalesce(new.email, ''));
  account_role text := lower(coalesce(meta->>'role', ''));
begin
  if account_role <> 'staff'
     and email like '%@uitm.edu.my'
     and email not like '%@student.uitm.edu.my' then
    account_role := 'staff';
  end if;
  if account_role <> 'staff' then
    account_role := 'student';
  end if;

  insert into public.profiles (
    id,
    full_name,
    role,
    student_id,
    staff_id,
    phone_number
  )
  values (
    new.id,
    coalesce(nullif(meta->>'full_name', ''), 'Student'),
    account_role,
    nullif(meta->>'student_id', ''),
    nullif(meta->>'staff_id', ''),
    nullif(meta->>'phone_number', '')
  )
  on conflict (id) do update set
    full_name = excluded.full_name,
    role = excluded.role,
    student_id = coalesce(excluded.student_id, public.profiles.student_id),
    staff_id = coalesce(excluded.staff_id, public.profiles.staff_id),
    phone_number = coalesce(excluded.phone_number, public.profiles.phone_number);

  return new;
end;
$$;
