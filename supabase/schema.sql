-- 카로그(CarLog) 서버 저장소 스키마
-- Supabase 대시보드 > SQL Editor 에 붙여넣고 Run 하세요. (한 번만 실행하면 됩니다)

create table if not exists public.carlog_states (
  user_id    uuid primary key references auth.users (id) on delete cascade,
  data       jsonb       not null,
  updated_at timestamptz not null default now()
);

alter table public.carlog_states enable row level security;

-- 로그인한 본인 행만 읽고 쓸 수 있어요.
drop policy if exists "carlog: read own"   on public.carlog_states;
drop policy if exists "carlog: insert own" on public.carlog_states;
drop policy if exists "carlog: update own" on public.carlog_states;
drop policy if exists "carlog: delete own" on public.carlog_states;

create policy "carlog: read own"   on public.carlog_states for select to authenticated using (auth.uid() = user_id);
create policy "carlog: insert own" on public.carlog_states for insert to authenticated with check (auth.uid() = user_id);
create policy "carlog: update own" on public.carlog_states for update to authenticated using (auth.uid() = user_id) with check (auth.uid() = user_id);
create policy "carlog: delete own" on public.carlog_states for delete to authenticated using (auth.uid() = user_id);
