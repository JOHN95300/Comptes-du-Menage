begin;
create or replace function public.initialize_household(p_date date,p_bank bigint,p_reserves jsonb) returns void language plpgsql security definer set search_path='' as $$
declare x jsonb; d jsonb;
begin
 if not exists(select 1 from public.members where id=auth.uid()) then raise exception 'Accès interdit'; end if;
 perform pg_catalog.pg_advisory_xact_lock(140014::bigint);
 if exists(select 1 from public.entries where data->>'type' is distinct from 'reference') then raise exception 'Base non vide : aucune donnée modifiée'; end if;
 if p_date is null or p_date < date '2025-01-01' or p_date > date '2035-12-31' or p_bank is null or abs(p_bank::numeric)>9007199254740991 then raise exception 'Date ou solde invalide'; end if;
 if p_reserves is null or jsonb_typeof(p_reserves)<>'array' or jsonb_array_length(p_reserves)>100 then raise exception 'Réserves invalides'; end if;
 d:=jsonb_build_object('type','initial','date',p_date,'amount',p_bank,'category','Solde initial','checked',true);
 perform public.save_entry(gen_random_uuid(),d,0);
 for x in select value from jsonb_array_elements(p_reserves) loop
 if coalesce(trim(x->>'reserve'),'')='' or coalesce((x->>'amount')::bigint,0)<=0 or (x->>'amount')::numeric>9007199254740991 then raise exception 'Réserve invalide'; end if;
 d:=jsonb_build_object('type','allocation','date',p_date,'amount',(x->>'amount')::bigint,'reserve',trim(x->>'reserve'),'category',trim(x->>'reserve'),'checked',true);
 perform public.save_entry(gen_random_uuid(),d,0);
 end loop;
end $$;
revoke all on function public.initialize_household(date,bigint,jsonb) from public,anon;
grant execute on function public.initialize_household(date,bigint,jsonb) to authenticated;
commit;
