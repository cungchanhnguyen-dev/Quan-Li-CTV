-- =====================================================================
-- CHỈ DÙNG CHO BACKEND THỬ NGHIỆM CỤC BỘ (dev/local-backend).
-- Tạo những thứ mà Supabase có sẵn để file migration thật chạy được trên PostgreSQL thường:
-- role anon/authenticated, schema auth, bảng auth.users, hàm auth.uid(), publication realtime.
-- KHÔNG chạy file này trên Supabase.
-- =====================================================================
do $$
begin
    if not exists (select from pg_roles where rolname = 'anon') then
        create role anon nologin;
    end if;
    if not exists (select from pg_roles where rolname = 'authenticated') then
        create role authenticated nologin;
    end if;
end $$;

create schema if not exists auth;

create table if not exists auth.users (
    id                  uuid primary key default gen_random_uuid(),
    email               text unique not null,
    encrypted_password  text not null,
    raw_user_meta_data  jsonb not null default '{}'::jsonb,
    created_at          timestamptz not null default now()
);

create table if not exists auth.refresh_tokens (
    token       text primary key,
    user_id     uuid not null references auth.users (id) on delete cascade,
    created_at  timestamptz not null default now()
);

-- Giống Supabase: lấy id người dùng từ claims của JWT mà lớp API đặt cho mỗi request.
create or replace function auth.uid()
returns uuid language sql stable
as $$
    select (nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'sub')::uuid;
$$;

grant usage on schema public to anon, authenticated;
grant usage on schema auth to anon, authenticated;
-- Supabase mặc định cấp quyền bảng cho anon/authenticated và dựa vào RLS; migration sẽ thu hẹp lại.
alter default privileges in schema public grant all on tables to anon, authenticated;

do $$
begin
    if not exists (select from pg_publication where pubname = 'supabase_realtime') then
        create publication supabase_realtime;
    end if;
end $$;
