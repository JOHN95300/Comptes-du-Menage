begin;
-- Sérialise toutes les écritures, y compris les clôtures.
create or replace function public.save_entry(p_id uuid,p_data jsonb,p_revision integer) returns integer language plpgsql security definer set search_path='' as $$
declare oldrow public.entries%rowtype; r integer; m text; k text;
begin
 if not exists(select 1 from public.members where id=auth.uid()) then raise exception 'Accès interdit'; end if;
 perform pg_catalog.pg_advisory_xact_lock(140014::bigint);
 select * into oldrow from public.entries where id=p_id;
 if coalesce(oldrow.revision,0)<>p_revision then raise exception 'Conflit de modification'; end if;
 k:=p_data->>'type';
 if k is null or k not in ('expense','income','allocation','release','initial','reference','template','skip','closure') then raise exception 'Type invalide'; end if;
 if oldrow.data->>'type'='closure' and k<>'closure' then raise exception 'Clôture protégée'; end if;
 if k='closure' then
 m:=p_data->>'month';
 if m is null or m !~ '^20[0-9]{2}-(0[1-9]|1[0-2])$' then raise exception 'Mois invalide'; end if;
 if oldrow.id is not null and (oldrow.data->>'type'<>'closure' or oldrow.data->>'month'<>m) then raise exception 'Clôture incompatible'; end if;
 if exists(select 1 from public.entries where id<>p_id and data->>'type'='closure' and data->>'month'=m) then raise exception 'Clôture déjà existante'; end if;
 if not coalesce((p_data->>'deleted')::boolean,false) and m>=to_char(current_timestamp at time zone 'Europe/Paris','YYYY-MM') then raise exception 'Mois non terminé'; end if;
 else
 if exists(select 1 from public.entries where data->>'type'='closure' and not coalesce((data->>'deleted')::boolean,false) and data->>'month' in (left(p_data->>'date',7),left(oldrow.data->>'date',7))) then raise exception 'Mois clôturé'; end if;
 end if;
 if oldrow.data->>'occurrence' is not null and (oldrow.data->>'occurrence') is distinct from (p_data->>'occurrence') then raise exception 'Échéance protégée'; end if;
 if p_data->>'occurrence' is not null and exists(select 1 from public.entries where id<>p_id and data->>'occurrence'=p_data->>'occurrence') then raise exception 'Échéance déjà enregistrée'; end if;
 r:=p_revision+1;
 insert into public.entries(id,data,revision,author) values(p_id,p_data,r,auth.uid()) on conflict(id) do update set data=excluded.data,revision=r,author=auth.uid(),changed_at=now();
 insert into public.history(entry_id,old_data,new_data,author) values(p_id,oldrow.data,p_data,auth.uid());
 return r;
end $$;
revoke all on function public.save_entry(uuid,jsonb,integer) from public,anon;
grant execute on function public.save_entry(uuid,jsonb,integer) to authenticated;
revoke all on public.members,public.entries,public.history from anon,authenticated;
grant select on public.members,public.entries,public.history to authenticated;
alter table public.members enable row level security;
alter table public.entries enable row level security;
alter table public.history enable row level security;
commit;
