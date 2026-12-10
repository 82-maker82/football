-- Run as project owner in Supabase SQL Editor. Repeatable, does not delete data.
begin;
create schema if not exists extensions;
create extension if not exists pgcrypto with schema extensions;
create schema if not exists football_private;
revoke all on schema football_private from public, anon, authenticated;
create table if not exists football_private.rooms (
  code text primary key, title text not null, password_hash text not null,
  owner_id text not null, closed boolean not null default false,
  created_at timestamptz not null default now()
);
create table if not exists football_private.members (
  code text not null references football_private.rooms(code) on delete cascade,
  id text not null, token_hash text not null, name text not null,
  slots jsonb not null default '[]'::jsonb, created_at timestamptz not null default now(),
  primary key(code,id), unique(code,name)
);
alter table football_private.rooms enable row level security;
alter table football_private.members enable row level security;
revoke all on all tables in schema football_private from public, anon, authenticated;

create or replace function football_private.token_hash(p_token text) returns text
language sql immutable strict set search_path = '' as $$
  select encode(extensions.digest(p_token, 'sha256'), 'hex');
$$;
create or replace function football_private.password_input(p_password text) returns text
language sql immutable strict set search_path = '' as $$
  select encode(extensions.digest(p_password, 'sha256'), 'hex');
$$;
create or replace function football_private.check_password(p_password text) returns void
language plpgsql set search_path = '' as $$ begin
  if p_password is null or char_length(p_password) not between 4 and 32 then
    raise exception '비밀번호는 4~32자로 입력해 주세요.';
  end if;
end $$;
create or replace function football_private.check_identity(p_code text,p_id text,p_token text,p_name text) returns void
language plpgsql set search_path = '' as $$ begin
  if p_code is null or p_code !~ '^[A-F0-9]{12}$' or p_id is null or p_id !~ '^[a-f0-9]{32}$' or p_token is null or p_token !~ '^[a-f0-9]{64}$' then
    raise exception '참여 정보가 올바르지 않아요.';
  end if;
  if p_name is null or char_length(btrim(p_name)) not between 1 and 24 then raise exception '별명은 1~24자로 입력해 주세요.'; end if;
end $$;
create or replace function football_private.room_view(p_code text) returns jsonb
language sql stable set search_path = '' as $$
  select jsonb_build_object('code',r.code,'title',r.title,'ownerId',r.owner_id,'members',
    coalesce((select jsonb_agg(jsonb_build_object('id',m.id,'name',m.name,'slots',m.slots) order by m.created_at,m.id) from football_private.members m where m.code=r.code),'[]'::jsonb))
  from football_private.rooms r where r.code=p_code and not r.closed;
$$;
create or replace function football_private.require_member(p_code text,p_id text,p_token text,p_owner boolean default false) returns void
language plpgsql set search_path = '' as $$ begin
  if not exists(select 1 from football_private.rooms r join football_private.members m on m.code=r.code where r.code=p_code and not r.closed and m.id=p_id and m.token_hash=football_private.token_hash(p_token) and (not p_owner or r.owner_id=p_id)) then
    raise exception '참여 권한을 확인할 수 없어요. 다시 참여해 주세요.';
  end if;
end $$;

create or replace function public.football_v4_list() returns jsonb
language sql stable security definer set search_path = '' as $$
  select coalesce(jsonb_agg(jsonb_build_object('code',r.code,'title',r.title,'count',(select count(*) from football_private.members m where m.code=r.code),'legacy',false) order by r.created_at desc),'[]'::jsonb)
  from football_private.rooms r where not r.closed;
$$;
create or replace function public.football_v4_create(p_code text,p_id text,p_token text,p_title text,p_name text,p_password text) returns jsonb
language plpgsql security definer set search_path = '' as $$ begin
  perform football_private.check_identity(p_code,p_id,p_token,p_name);
  perform football_private.check_password(p_password);
  if p_title is null or char_length(btrim(p_title)) not between 1 and 50 then raise exception '모임 이름은 1~50자로 입력해 주세요.'; end if;
  insert into football_private.rooms(code,title,password_hash,owner_id) values(p_code,btrim(p_title),extensions.crypt(football_private.password_input(p_password),extensions.gen_salt('bf',10)),p_id);
  insert into football_private.members(code,id,token_hash,name) values(p_code,p_id,football_private.token_hash(p_token),btrim(p_name));
  return football_private.room_view(p_code);
end $$;
create or replace function public.football_v4_join(p_code text,p_id text,p_token text,p_name text,p_password text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare r football_private.rooms%rowtype; m football_private.members%rowtype; begin
  perform football_private.check_identity(p_code,p_id,p_token,p_name);
  perform football_private.check_password(p_password);
  select * into r from football_private.rooms where code=p_code and not closed for update;
  if not found then raise exception '종료되었거나 없는 모임이에요.'; end if;
  if extensions.crypt(football_private.password_input(p_password),r.password_hash) is distinct from r.password_hash then raise exception '모임 비밀번호가 맞지 않아요.'; end if;
  select * into m from football_private.members where code=p_code and id=p_id;
  if found then
    if m.token_hash is distinct from football_private.token_hash(p_token) or m.name is distinct from btrim(p_name) then raise exception '참여 정보가 일치하지 않아요.'; end if;
  else
    if exists(select 1 from football_private.members where code=p_code and name=btrim(p_name)) then raise exception '이미 사용 중인 별명이에요. 기존 기기에서 참여하거나 다른 별명을 사용해 주세요.'; end if;
    if (select count(*) from football_private.members where code=p_code)>=100 then raise exception '모임은 최대 100명까지 참여할 수 있어요.'; end if;
    insert into football_private.members(code,id,token_hash,name) values(p_code,p_id,football_private.token_hash(p_token),btrim(p_name));
  end if;
  return football_private.room_view(p_code);
end $$;
create or replace function public.football_v4_get(p_code text,p_id text,p_token text) returns jsonb
language plpgsql security definer set search_path = '' as $$ begin
  perform football_private.require_member(p_code,p_id,p_token);
  return football_private.room_view(p_code);
end $$;
create or replace function public.football_v4_save(p_code text,p_id text,p_token text,p_slots jsonb) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare s jsonb; a integer; b integer; d date; clean jsonb := '[]'::jsonb; begin
  perform 1 from football_private.rooms where code=p_code and not closed for update;
  perform football_private.require_member(p_code,p_id,p_token);
  if p_slots is null or jsonb_typeof(p_slots) <> 'array' then raise exception '일정 형식이 올바르지 않아요.'; end if;
  if jsonb_array_length(p_slots)>100 then raise exception '일정은 최대 100개까지 저장할 수 있어요.'; end if;
  for s in select value from jsonb_array_elements(p_slots) loop
    if jsonb_typeof(s) is distinct from 'object' or coalesce(s->>'date','') !~ '^\d{4}-\d{2}-\d{2}$' or coalesce(s->>'start','') !~ '^\d{1,4}$' or coalesce(s->>'end','') !~ '^\d{1,4}$' then raise exception '일정 형식이 올바르지 않아요.'; end if;
    d := (s->>'date')::date; a := (s->>'start')::integer; b := (s->>'end')::integer;
    if a<0 or b>1440 or a>=b or a%60<>0 or b%60<>0 then raise exception '시간은 1시간 단위로 선택해 주세요.'; end if;
    clean := clean || jsonb_build_array(jsonb_build_object('date',to_char(d,'YYYY-MM-DD'),'start',a,'end',b));
  end loop;
  update football_private.members set slots=clean where code=p_code and id=p_id;
  return football_private.room_view(p_code);
end $$;
create or replace function public.football_v4_password(p_code text,p_id text,p_token text,p_password text) returns jsonb
language plpgsql security definer set search_path = '' as $$ begin
  perform 1 from football_private.rooms where code=p_code and not closed for update;
  perform football_private.require_member(p_code,p_id,p_token,true);
  perform football_private.check_password(p_password);
  update football_private.rooms set password_hash=extensions.crypt(football_private.password_input(p_password),extensions.gen_salt('bf',10)) where code=p_code;
  return football_private.room_view(p_code);
end $$;
create or replace function public.football_v4_close(p_code text,p_id text,p_token text) returns jsonb
language plpgsql security definer set search_path = '' as $$ begin
  perform 1 from football_private.rooms where code=p_code and not closed for update;
  perform football_private.require_member(p_code,p_id,p_token,true);
  update football_private.rooms set closed=true where code=p_code;
  return jsonb_build_object('closed',true);
end $$;
revoke all on all functions in schema football_private from public, anon, authenticated;
revoke all on function public.football_v4_list(), public.football_v4_create(text,text,text,text,text,text), public.football_v4_join(text,text,text,text,text), public.football_v4_get(text,text,text), public.football_v4_save(text,text,text,jsonb), public.football_v4_password(text,text,text,text), public.football_v4_close(text,text,text) from public, anon, authenticated;
grant execute on function public.football_v4_list(), public.football_v4_create(text,text,text,text,text,text), public.football_v4_join(text,text,text,text,text), public.football_v4_get(text,text,text), public.football_v4_save(text,text,text,jsonb), public.football_v4_password(text,text,text,text), public.football_v4_close(text,text,text) to anon, authenticated;
notify pgrst, 'reload schema';
commit;
