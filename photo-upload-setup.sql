-- ============================================================
-- 하객 사진 업로드 설정 (Supabase 대시보드 > SQL Editor 에서 한 번만 실행)
--
-- ⚠️ 아래 'YOUR_ADMIN_EMAIL@example.com' 을 본인(신랑/신부)이
--    Authentication > Users 에서 만들 관리자 계정 이메일로 바꾼 뒤 실행하세요.
-- ============================================================

-- 1) 비공개 버킷 (사진 1장 최대 5MB, 이미지 형식만)
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('wedding-photos', 'wedding-photos', false, 5242880,
        array['image/jpeg','image/png','image/webp','image/heic','image/heif'])
on conflict (id) do update
  set public = false,
      file_size_limit = 5242880,
      allowed_mime_types = array['image/jpeg','image/png','image/webp','image/heic','image/heif'];

-- 2) 하객(비로그인): 업로드만 가능. 목록/조회/삭제/덮어쓰기는 불가
drop policy if exists "guests can upload photos" on storage.objects;
create policy "guests can upload photos"
  on storage.objects for insert
  to anon
  with check (bucket_id = 'wedding-photos');

-- 3) 관리자: 로그인한 관리자 이메일만 조회/삭제 가능
drop policy if exists "admin can view photos" on storage.objects;
create policy "admin can view photos"
  on storage.objects for select
  to authenticated
  using (bucket_id = 'wedding-photos'
         and (auth.jwt() ->> 'email') = 'YOUR_ADMIN_EMAIL@example.com');

drop policy if exists "admin can delete photos" on storage.objects;
create policy "admin can delete photos"
  on storage.objects for delete
  to authenticated
  using (bucket_id = 'wedding-photos'
         and (auth.jwt() ->> 'email') = 'YOUR_ADMIN_EMAIL@example.com');
