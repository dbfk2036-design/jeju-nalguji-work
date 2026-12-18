-- 날궂이 제주 — Supabase 표와 접근 규칙
-- Supabase 대시보드 > SQL Editor 에 붙여 넣어 한 번 실행해요. (비밀 값은 하나도 없어요)
-- 로그인은 Supabase Auth 를 쓰고, 아이디는 '아이디@members.nalguji.app' 형태의 내부용 이메일로 바꿔서 넣어요.
-- 비밀번호는 Supabase Auth 가 되돌릴 수 없는 해시(bcrypt)로 저장해요. 이 앱은 비밀번호를 받지도 저장하지도 않아요.

-- ───── 1. 표 6개 ─────
create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  username text not null unique check (username ~ '^[a-z0-9_]{4,20}$'),
  role text not null default '일반' check (role in ('일반','관리자')),
  created_at timestamptz not null default now(),
  last_login timestamptz
);
create table if not exists public.activity (
  id bigserial primary key,
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  type text not null check (type in ('chat','plan','vote')),
  text text not null check (char_length(text) <= 300),
  t timestamptz not null default now()
);
create table if not exists public.recommendations (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  data jsonb not null,
  created_at timestamptz not null default now()
);
create table if not exists public.data_overrides (
  file text primary key check (file in ('oreums.json','places.json')),
  doc jsonb not null default '{}'::jsonb,
  updated_at timestamptz not null default now()
);
create table if not exists public.data_history (
  id bigserial primary key,
  t timestamptz not null default now(),
  admin text not null,
  file text, name text, field text,
  old jsonb, new jsonb,
  revert boolean not null default false
);
create table if not exists public.admin_log (
  id bigserial primary key,
  t timestamptz not null default now(),
  admin text not null,
  what text not null
);
create index if not exists activity_user_t on public.activity(user_id, t);
create index if not exists recs_user_t on public.recommendations(user_id, created_at);

-- ───── 2. 관리자 확인 (서버 쪽에서 요청마다 다시 확인해요) ─────
create or replace function public.is_admin() returns boolean
language sql security definer stable set search_path = '' as $$
  select exists (select 1 from public.profiles where id = auth.uid() and role = '관리자')
$$;

-- ───── 3. 가입하면 profiles 한 줄을 자동으로 만들어요 (역할은 항상 '일반', 'admin' 아이디는 가입 불가) ─────
create or replace function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = '' as $$
declare u text := lower(coalesce(new.raw_user_meta_data->>'username', ''));
begin
  if u = 'admin' or u !~ '^[a-z0-9_]{4,20}$' then raise exception '쓸 수 없는 아이디야'; end if;
  insert into public.profiles(id, username, role) values (new.id, u, '일반');
  return new;
end $$;
drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users for each row execute function public.handle_new_user();

-- ───── 4. 접근 규칙 (RLS): 내 것만 읽고 쓰기. 관리자도 남의 질문·추천 내용은 직접 못 봐요 ─────
alter table public.profiles enable row level security;
alter table public.activity enable row level security;
alter table public.recommendations enable row level security;
alter table public.data_overrides enable row level security;
alter table public.data_history enable row level security;
alter table public.admin_log enable row level security;

drop policy if exists profiles_read on public.profiles;
create policy profiles_read on public.profiles for select to authenticated using (id = auth.uid() or public.is_admin());

drop policy if exists activity_read on public.activity;
drop policy if exists activity_add on public.activity;
drop policy if exists activity_del on public.activity;
create policy activity_read on public.activity for select to authenticated using (user_id = auth.uid());
create policy activity_add  on public.activity for insert to authenticated with check (user_id = auth.uid());
create policy activity_del  on public.activity for delete to authenticated using (user_id = auth.uid());

drop policy if exists recs_read on public.recommendations;
drop policy if exists recs_add on public.recommendations;
drop policy if exists recs_del on public.recommendations;
create policy recs_read on public.recommendations for select to authenticated using (user_id = auth.uid());
create policy recs_add  on public.recommendations for insert to authenticated with check (user_id = auth.uid());
create policy recs_del  on public.recommendations for delete to authenticated using (user_id = auth.uid());

drop policy if exists overrides_read on public.data_overrides;
create policy overrides_read on public.data_overrides for select to anon, authenticated using (true);   -- 서비스 데이터는 누구나 읽어요 (쓰기는 관리자 함수로만)

drop policy if exists history_read on public.data_history;
create policy history_read on public.data_history for select to authenticated using (public.is_admin());
drop policy if exists adminlog_read on public.admin_log;
create policy adminlog_read on public.admin_log for select to authenticated using (public.is_admin());

-- 표 접근 권한: 필요한 것만 열어요 (역할·관리자 기록은 클라이언트가 직접 못 고쳐요)
revoke all on public.profiles, public.activity, public.recommendations, public.data_overrides, public.data_history, public.admin_log from anon, authenticated;
grant select on public.profiles to authenticated;
grant select, insert, delete on public.activity, public.recommendations to authenticated;
grant usage, select on sequence public.activity_id_seq to authenticated;
grant select on public.data_overrides to anon, authenticated;
grant select on public.data_history, public.admin_log to authenticated;

-- ───── 5. 함수: 로그인 기록, 관리자 전용 기능 (모두 안에서 관리자인지 확인해요) ─────
create or replace function public.touch_login() returns jsonb
language plpgsql security definer set search_path = '' as $$
declare p public.profiles;
begin
  update public.profiles set last_login = now() where id = auth.uid() returning * into p;
  if p.id is null then raise exception '가입 정보가 없어'; end if;
  return jsonb_build_object('id', p.username, 'admin', p.role = '관리자');
end $$;

create or replace function public.admin_members() returns jsonb
language plpgsql security definer set search_path = '' as $$
begin
  if not public.is_admin() then raise exception '관리자만 쓸 수 있어'; end if;
  return jsonb_build_object('회원', coalesce((select jsonb_agg(jsonb_build_object('id', username, '가입', created_at, '최근로그인', last_login, '잠김', false, '관리자', role = '관리자', '역할', role) order by created_at) from public.profiles), '[]'::jsonb));
end $$;

create or replace function public.admin_member(p_username text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare p public.profiles; me text;
begin
  if not public.is_admin() then raise exception '관리자만 쓸 수 있어'; end if;
  select * into p from public.profiles where username = lower(p_username);
  if p.id is null then raise exception '없는 아이디야'; end if;
  select username into me from public.profiles where id = auth.uid();
  insert into public.admin_log(admin, what) values (me, '회원 이용 기록 열람: ' || p.username);
  return jsonb_build_object('id', p.username, '역할', p.role, '가입', p.created_at, '최근로그인', p.last_login,
    '활동', coalesce((select jsonb_agg(jsonb_build_object('t', t, 'type', type, 'text', text) order by t) from (select * from public.activity where user_id = p.id order by t desc limit 30) a), '[]'::jsonb),
    '추천', coalesce((select jsonb_agg((r.data || jsonb_build_object('id', r.id, '일시', r.created_at)) order by r.created_at) from public.recommendations r where r.user_id = p.id), '[]'::jsonb));
end $$;

create or replace function public.admin_delete_member(p_username text) returns void
language plpgsql security definer set search_path = '' as $$
declare p public.profiles; me text;
begin
  if not public.is_admin() then raise exception '관리자만 쓸 수 있어'; end if;
  select * into p from public.profiles where username = lower(p_username);
  if p.id is null then raise exception '없는 아이디야'; end if;
  if p.role = '관리자' then raise exception '관리자 계정은 지울 수 없어'; end if;
  select username into me from public.profiles where id = auth.uid();
  delete from auth.users where id = p.id;     -- profiles·activity·recommendations 도 함께 지워져요
  insert into public.admin_log(admin, what) values (me, '회원 삭제(기록 포함): ' || p.username);
end $$;

create or replace function public.admin_stats(p_names text[]) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare r jsonb;
begin
  if not public.is_admin() then raise exception '관리자만 쓸 수 있어'; end if;
  select jsonb_build_object(
    '회원수', (select count(*) from public.profiles where role <> '관리자'),
    '오늘가입', (select count(*) from public.profiles where role <> '관리자' and created_at::date = (now() at time zone 'Asia/Seoul')::date),
    '이번주가입', (select count(*) from public.profiles where role <> '관리자' and created_at > now() - interval '7 days'),
    '몽이질문', (select count(*) from public.activity where type = 'chat'),
    '일정담기', (select count(*) from public.activity where type = 'plan'),
    '좋아요', (select count(*) from public.activity where type = 'vote' and text like '%좋아요'),
    '별로예요', (select count(*) from public.activity where type = 'vote' and text like '%별로예요'),
    '추천횟수', (select count(*) from public.recommendations),
    '추천없음', (select count(*) from public.recommendations where data->>'결과' = '없음'),
    'AI추천', (select count(*) from public.recommendations where data->>'방식' = 'AI'),
    '이동수단', coalesce((select jsonb_agg(jsonb_build_object('이름', k, '횟수', c)) from (select data->'조건'->>'이동수단' k, count(*) c from public.recommendations group by 1 order by 2 desc limit 5) x where k is not null), '[]'::jsonb),
    '시간', coalesce((select jsonb_agg(jsonb_build_object('이름', k, '횟수', c)) from (select data->'조건'->>'가능한_시간' k, count(*) c from public.recommendations group by 1 order by 2 desc limit 5) x where k is not null), '[]'::jsonb),
    '동행', coalesce((select jsonb_agg(jsonb_build_object('이름', k, '횟수', c)) from (select data->'조건'->>'동행' k, count(*) c from public.recommendations group by 1 order by 2 desc limit 5) x where k is not null), '[]'::jsonb),
    '많이추천된오름', coalesce((select jsonb_agg(jsonb_build_object('이름', k, '횟수', c)) from (select e->>'오름' k, count(*) c from public.recommendations, jsonb_array_elements(data->'추천') e group by 1 order by 2 desc limit 5) x where k is not null), '[]'::jsonb),
    '많이물어본곳', coalesce((select jsonb_agg(jsonb_build_object('이름', n, '횟수', c)) from (select n, count(*) c from unnest(coalesce(p_names, '{}')) n join public.activity a on a.type = 'chat' and length(regexp_replace(n, '[·( ].*$', '')) >= 2 and replace(a.text, ' ', '') like '%' || regexp_replace(n, '[·( ].*$', '') || '%' group by n order by 2 desc limit 5) y), '[]'::jsonb)
  ) into r;
  return r;
end $$;

create or replace function public.admin_save_data(p_file text, p_doc jsonb, p_log text, p_hist jsonb default null) returns void
language plpgsql security definer set search_path = '' as $$
declare me text;
begin
  if not public.is_admin() then raise exception '관리자만 쓸 수 있어'; end if;
  if p_file not in ('oreums.json','places.json') then raise exception '없는 자료야'; end if;
  select username into me from public.profiles where id = auth.uid();
  insert into public.data_overrides(file, doc, updated_at) values (p_file, p_doc, now())
    on conflict (file) do update set doc = excluded.doc, updated_at = now();
  if p_hist is not null then
    insert into public.data_history(admin, file, name, field, old, new, revert)
    values (me, p_file, p_hist->>'이름', p_hist->>'field', p_hist->'old', p_hist->'new', coalesce((p_hist->>'되돌림')::boolean, false));
  end if;
  insert into public.admin_log(admin, what) values (me, left(p_log, 200));
end $$;

-- 함수는 로그인한 사람만 부를 수 있고, 관리자 확인은 함수 안에서 한 번 더 해요
revoke execute on function public.is_admin(), public.touch_login(), public.admin_members(), public.admin_member(text), public.admin_delete_member(text), public.admin_stats(text[]), public.admin_save_data(text, jsonb, text, jsonb) from public, anon;
grant execute on function public.is_admin(), public.touch_login(), public.admin_members(), public.admin_member(text), public.admin_delete_member(text), public.admin_stats(text[]), public.admin_save_data(text, jsonb, text, jsonb) to authenticated;

-- ───── 6. 처음 관리자 한 명 정하기 (가입은 앱에서 하고, 아래는 SQL Editor 에서 직접 실행해요) ─────
-- update public.profiles set role = '관리자' where username = '내_아이디';
