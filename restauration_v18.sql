begin;
create or replace function public.restore_household_v18(p_rows jsonb) returns integer
language plpgsql security definer set search_path='' as $$
declare x jsonb; d jsonb; ident uuid; n integer:=0; existing jsonb;
begin
 if not exists(select 1 from public.members where id=auth.uid()) then raise exception 'Accès interdit'; end if;
 perform pg_catalog.pg_advisory_xact_lock(140014::bigint);
 if exists(select 1 from public.entries where data->>'type' is distinct from 'reference') then raise exception 'Restauration complète réservée à une base sans écritures'; end if;
 if p_rows is null or jsonb_typeof(p_rows)<>'array' then raise exception 'Format invalide'; end if;
 if jsonb_array_length(p_rows)>20000 then raise exception 'Sauvegarde trop volumineuse'; end if;
 if exists(select 1 from jsonb_array_elements(p_rows) a group by (a->>'id')::uuid having count(*)>1) then raise exception 'Identifiants en double'; end if;
 for x in select value from jsonb_array_elements(p_rows) order by case when value->'data'->>'type'='closure' then 1 else 0 end loop
  ident:=(x->>'id')::uuid; d:=x->'data';
  if ident is null or d is null or jsonb_typeof(d)<>'object' then raise exception 'Écriture invalide'; end if;
  if d->>'type' in ('expense','income','allocation','release','initial') then
   if d->>'date' is null or (d->>'date')::date not between date '2025-01-01' and date '2035-12-31' or d->>'amount' is null or abs((d->>'amount')::bigint::numeric)>9007199254740991 then raise exception 'Date ou montant invalide'; end if;
  end if;
  select data into existing from public.entries where id=ident;
  if found then
   if existing is distinct from d then raise exception 'Référentiel incompatible'; end if;
  else
   perform public.save_entry(ident,d,0); n:=n+1;
  end if;
 end loop;
 return n;
end $$;
revoke all on function public.restore_household_v18(jsonb) from public,anon;
grant execute on function public.restore_household_v18(jsonb) to authenticated;
commit;
