-- ============================================================
-- 방명록 보안 강화 (Supabase 대시보드 > SQL Editor 에서 한 번만 실행)
--
-- 하는 일
--  1) 누구나 삭제/직접 쓰기 정책을 없애고, 글쓰기·삭제를 서버 함수로만 허용
--  2) 글을 쓸 때 "기기별 비밀 번호표"를 따로 저장 → 번호표가 맞는 사람만 삭제 가능
--  3) 이름 20자, 내용 300자 제한을 서버에서도 검사 (화면 제한 우회 방지)
-- 하객 화면은 그대로입니다 (로그인 없음, 내가 쓴 글에만 삭제 버튼).
-- 반드시 이 SQL을 먼저 실행한 뒤에 사이트(index.html)를 배포하세요.
-- ============================================================

-- 번호표 보관 테이블: 정책을 하나도 만들지 않으므로 하객은 읽을 수도 쓸 수도 없음
create table if not exists public.guestbook_owner (
  entry_id text primary key,
  token    text not null
);
alter table public.guestbook_owner enable row level security;
revoke all on public.guestbook_owner from anon, authenticated;

-- 글쓰기: 서버 함수로만 가능 (길이 검사 + 번호표 저장)
create or replace function public.add_guestbook(p_name text, p_message text, p_token text)
returns text
language plpgsql
security definer
set search_path = public
as $$
declare
  v_id text;
  v_name text := btrim(coalesce(p_name, ''));
  v_msg  text := btrim(coalesce(p_message, ''));
begin
  if char_length(v_name) < 1 or char_length(v_name) > 20 then
    raise exception 'invalid name length';
  end if;
  if char_length(v_msg) < 1 or char_length(v_msg) > 300 then
    raise exception 'invalid message length';
  end if;
  if p_token is null or char_length(p_token) < 16 or char_length(p_token) > 100 then
    raise exception 'invalid token';
  end if;

  insert into public.guestbook (name, message)
  values (v_name, v_msg)
  returning id::text into v_id;

  insert into public.guestbook_owner (entry_id, token) values (v_id, p_token);
  return v_id;
end;
$$;

-- 삭제: 번호표가 일치할 때만 (일치하면 true, 아니면 false)
create or replace function public.delete_my_guestbook(p_id text, p_token text)
returns boolean
language plpgsql
security definer
set search_path = public
as $$
declare
  v_count int;
begin
  if not exists (
    select 1 from public.guestbook_owner where entry_id = p_id and token = p_token
  ) then
    return false;
  end if;
  delete from public.guestbook where id::text = p_id;
  get diagnostics v_count = row_count;
  delete from public.guestbook_owner where entry_id = p_id;
  return v_count > 0;
end;
$$;

revoke all on function public.add_guestbook(text, text, text) from public;
revoke all on function public.delete_my_guestbook(text, text) from public;
grant execute on function public.add_guestbook(text, text, text) to anon, authenticated;
grant execute on function public.delete_my_guestbook(text, text) to anon, authenticated;

-- 기존의 위험한 정책 제거 (직접 쓰기/삭제는 이제 함수로만 가능, 읽기 정책은 그대로 유지)
drop policy if exists "누구나 삭제" on public.guestbook;
drop policy if exists "누구나 쓰기" on public.guestbook;

-- ------------------------------------------------------------
-- (문제가 생겼을 때 되돌리는 SQL — 평소에는 실행하지 마세요)
-- create policy "누구나 쓰기" on public.guestbook for insert to anon with check (true);
-- create policy "누구나 삭제" on public.guestbook for delete to anon using (true);
-- ------------------------------------------------------------
