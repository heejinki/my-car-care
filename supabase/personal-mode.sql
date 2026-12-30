-- Supabase SQL Editor에서 한 번 실행하세요.
-- 기존 데이터를 복사/이동/삭제하지 않습니다. 지정 계정의 기존 행만 사용합니다.
-- 실행 후 누구나 이 앱의 공개 API로 해당 기록을 읽고 수정할 수 있습니다.
begin;

do $$
begin
  if (select count(*) from auth.users where lower(email) = 'kimhijin1@naver.com') <> 1 then
    raise exception '대상 계정을 정확히 하나 찾을 수 없습니다. 변경을 중단합니다.';
  end if;
  if not exists (
    select 1 from public.carlog_states s join auth.users u on u.id = s.user_id
    where lower(u.email) = 'kimhijin1@naver.com' and jsonb_typeof(s.data) = 'object'
  ) then
    raise exception '대상 계정의 기존 기록이 없습니다. 변경을 중단합니다.';
  end if;
end $$;

create or replace function public.carlog_personal_read()
returns table(data jsonb, updated_at timestamptz)
language sql security definer set search_path = ''
as $$
  select s.data, s.updated_at
  from public.carlog_states s join auth.users u on u.id = s.user_id
  where lower(u.email) = 'kimhijin1@naver.com';
$$;

create or replace function public.carlog_personal_write(new_data jsonb, expected_updated_at timestamptz)
returns table(updated_at timestamptz)
language plpgsql security definer set search_path = ''
as $$
begin
  if jsonb_typeof(new_data) is distinct from 'object'
    or jsonb_typeof(new_data->'car') is distinct from 'object'
    or jsonb_typeof(new_data->'records') is distinct from 'array'
    or jsonb_typeof(new_data->'fills') is distinct from 'array' then
    raise exception using errcode = '22023', message = 'Invalid CarLog data';
  end if;
  return query
    update public.carlog_states s
      set data = new_data, updated_at = greatest(clock_timestamp(), s.updated_at + interval '1 microsecond')
      from auth.users u
      where u.id = s.user_id and lower(u.email) = 'kimhijin1@naver.com'
        and s.updated_at = expected_updated_at
      returning s.updated_at;
  if not found then
    raise exception '기록이 변경되었거나 대상 기록이 없습니다. 먼저 서버 기록을 확인하세요.';
  end if;
end $$;

-- 테이블의 기존 RLS는 유지합니다. 계정/행을 선택하는 인수도 제공하지 않습니다.
revoke all on function public.carlog_personal_read() from public;
revoke all on function public.carlog_personal_write(jsonb, timestamptz) from public;
grant execute on function public.carlog_personal_read() to anon, authenticated;
grant execute on function public.carlog_personal_write(jsonb, timestamptz) to anon, authenticated;
notify pgrst, 'reload schema';
commit;
