begin;
select pg_catalog.pg_advisory_xact_lock(140014::bigint);
create table if not exists public.household_generation (singleton boolean primary key check(singleton), epoch integer not null check(epoch>=0));
insert into public.household_generation values(true,0) on conflict do nothing;
alter table public.household_generation enable row level security;
revoke all on public.household_generation from public,anon,authenticated;
create or replace function public.household_epoch() returns integer language plpgsql security definer set search_path='' as $$
begin
 if not exists(select 1 from public.members where id=auth.uid()) then raise exception 'Accès interdit'; end if;
 return (select epoch from public.household_generation where singleton);
end $$;
create or replace function public.save_entry_v193(p_epoch integer,p_id uuid,p_data jsonb,p_revision integer) returns integer language plpgsql security definer set search_path='' as $$
begin
 perform pg_catalog.pg_advisory_xact_lock(140014::bigint);
 if p_epoch is distinct from public.household_epoch() then raise exception 'Ancienne génération : écriture refusée'; end if;
 return public.save_entry(p_id,p_data,p_revision);
end $$;
revoke all on function public.save_entry(uuid,jsonb,integer) from public,anon,authenticated;
revoke all on function public.save_entry_v193(integer,uuid,jsonb,integer) from public,anon;
grant execute on function public.save_entry_v193(integer,uuid,jsonb,integer) to authenticated;
create or replace function public.initialize_household_v193(p_epoch integer,p_date date,p_bank bigint,p_reserves jsonb) returns void language plpgsql security definer set search_path='' as $$
begin
 perform pg_catalog.pg_advisory_xact_lock(140014::bigint);
 if p_epoch is distinct from public.household_epoch() then raise exception 'Ancienne génération : écriture refusée'; end if;
 perform public.initialize_household(p_date,p_bank,p_reserves);
end $$;
revoke all on function public.initialize_household(date,bigint,jsonb) from public,anon,authenticated;
revoke all on function public.initialize_household_v193(integer,date,bigint,jsonb) from public,anon;
grant execute on function public.initialize_household_v193(integer,date,bigint,jsonb) to authenticated;
create or replace function public.restore_household_v193(p_epoch integer,p_rows jsonb) returns integer language plpgsql security definer set search_path='' as $$
begin
 perform pg_catalog.pg_advisory_xact_lock(140014::bigint);
 if p_epoch is distinct from public.household_epoch() then raise exception 'Ancienne génération : écriture refusée'; end if;
 return public.restore_household_v18(p_rows);
end $$;
revoke all on function public.restore_household_v18(jsonb) from public,anon,authenticated;
revoke all on function public.restore_household_v193(integer,jsonb) from public,anon;
grant execute on function public.restore_household_v193(integer,jsonb) to authenticated;
revoke all on function public.household_epoch() from public,anon;
grant execute on function public.household_epoch() to authenticated;
commit;
