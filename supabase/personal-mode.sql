-- One-time migration from the previous personal mode. Supply a bcrypt verifier privately before running.
begin;
do $$ begin if coalesce(current_setting('carlog.pin_verifier',true),'') !~ '^[$]2[aby][$][0-9]{2}[$].{53}$' then raise exception 'Configure carlog.pin_verifier first'; end if; end $$;
create schema carlog_private;
revoke all on schema carlog_private from public, anon, authenticated;
create table carlog_private.lock_settings(singleton boolean primary key check(singleton), verifier text not null, failures integer not null default 0, blocked_until timestamptz);
insert into carlog_private.lock_settings(singleton,verifier) values (true,current_setting('carlog.pin_verifier'));
create table carlog_private.sessions(token_hash bytea primary key, expires_at timestamptz not null);
revoke all on all tables in schema carlog_private from public, anon, authenticated;
alter table carlog_private.lock_settings enable row level security;
alter table carlog_private.sessions enable row level security;
revoke all on function public.carlog_personal_read(),public.carlog_personal_write(jsonb,timestamptz) from public,anon,authenticated;
alter function public.carlog_personal_read() set schema carlog_private;
alter function public.carlog_personal_write(jsonb,timestamptz) set schema carlog_private;

create function public.carlog_unlock(pin text) returns jsonb language plpgsql security definer set search_path='' as $$
declare cfg carlog_private.lock_settings%rowtype; ticket text;
begin
 select * into strict cfg from carlog_private.lock_settings where singleton for update;
 if cfg.blocked_until > clock_timestamp() then
   return jsonb_build_object('retry',ceil(extract(epoch from cfg.blocked_until-clock_timestamp())));
 end if;
 if pin is null or pin !~ '^[0-9]{4}$' or extensions.crypt(pin,cfg.verifier) is distinct from cfg.verifier then
   update carlog_private.lock_settings set failures=(failures+1)%5,
     blocked_until=case when failures>=4 then clock_timestamp()+interval '5 minutes' end where singleton;
   return jsonb_build_object('retry',case when cfg.failures>=4 then 300 else 0 end);
 end if;
 update carlog_private.lock_settings set failures=0,blocked_until=null where singleton;
 delete from carlog_private.sessions where expires_at<=clock_timestamp();
 ticket:=encode(extensions.gen_random_bytes(32),'hex');
 insert into carlog_private.sessions values (extensions.digest(ticket,'sha256'),clock_timestamp()+interval '12 hours');
 return jsonb_build_object('ticket',ticket);
end $$;

create function carlog_private.require_ticket(ticket text) returns void language plpgsql set search_path='' as $$
begin
 if not exists(select 1 from carlog_private.sessions where token_hash=extensions.digest(ticket,'sha256') and expires_at>clock_timestamp()) then
   raise exception using errcode='42501',message='Locked';
 end if;
end $$;
create function public.carlog_read_locked(ticket text) returns table(data jsonb,updated_at timestamptz)
language plpgsql security definer set search_path='' as $$
begin
 perform carlog_private.require_ticket(ticket);
 return query select * from carlog_private.carlog_personal_read();
end $$;
create function public.carlog_write_locked(ticket text,new_data jsonb,expected_updated_at timestamptz) returns table(updated_at timestamptz)
language plpgsql security definer set search_path='' as $$
begin
 perform carlog_private.require_ticket(ticket);
 return query select * from carlog_private.carlog_personal_write(new_data,expected_updated_at);
end $$;
revoke all on function public.carlog_unlock(text), public.carlog_read_locked(text), public.carlog_write_locked(text,jsonb,timestamptz) from public;
grant execute on function public.carlog_unlock(text), public.carlog_read_locked(text), public.carlog_write_locked(text,jsonb,timestamptz) to anon,authenticated;
notify pgrst,'reload schema';
commit;