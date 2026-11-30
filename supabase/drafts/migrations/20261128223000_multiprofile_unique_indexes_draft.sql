-- SoundTeam SaaS: allow multiple profiles per Auth account.
-- DRAFT ONLY. Must run only after the new invitation/profile-selection flow,
-- trigger protections, and RPC v2 have been implemented and tested.
-- Never apply this before retiring the automatic email claim path.
-- This file intentionally ends in ROLLBACK.

begin;

-- The old partial UNIQUE(user_id) index enforces one profile per Auth account.
-- Replace it with a normal lookup index; the user_id column itself still stores
-- at most one Auth user per profile row.
drop index if exists public.integrantes_user_id_unique;

create index if not exists integrantes_user_id_lookup_idx
  on public.integrantes (user_id)
  where user_id is not null;

-- Email is invitation/contact data, not a unique identity key. A person may
-- hold several profiles with the same email in one or more organizations.
-- The historical name *_key may refer to either a UNIQUE constraint or index;
-- detect and remove the correct object type instead of assuming.
do $block$
declare
  v_constraint_name text;
begin
  select con.conname
  into v_constraint_name
  from pg_constraint con
  join pg_class idx on idx.oid = con.conindid
  where con.conrelid = 'public.integrantes'::regclass
    and idx.relname = 'integrantes_email_key'
    and con.contype = 'u';

  if v_constraint_name is not null then
    execute format(
      'alter table public.integrantes drop constraint %I',
      v_constraint_name
    );
  else
    execute 'drop index if exists public.integrantes_email_key';
  end if;
end;
$block$;

create index if not exists integrantes_org_email_lookup_idx
  on public.integrantes (organizacion_id, lower(btrim(email)))
  where email is not null;

-- Diagnostic: duplicates are now allowed and expected when one Auth user has
-- multiple profiles or when a contact email is reused across profiles.
select user_id, count(*) as perfiles
from public.integrantes
where user_id is not null
group by user_id
having count(*) > 1;

select lower(btrim(email)) as email_normalizado, count(*) as perfiles
from public.integrantes
where email is not null
group by lower(btrim(email))
having count(*) > 1;

-- Safety requirement: the BEFORE UPDATE trigger and invitation RPC must enforce
-- that a profile already linked to one Auth user cannot be claimed by another.
-- Do not remove or weaken soundteam_proteger_integrantes to make this work.

rollback;
