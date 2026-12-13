-- =====================================================================
-- CHỈ DÙNG CHO BACKEND THỬ NGHIỆM CỤC BỘ (dev/local-backend).
-- Bản rút gọn của schema `storage` mà Supabase có sẵn, đủ để migration về kho ảnh chạy được
-- và để RLS trên storage.objects được PostgreSQL thực thi thật. KHÔNG chạy file này trên Supabase.
-- =====================================================================
create schema if not exists storage;

create table if not exists storage.buckets (
    id                  text primary key,
    name                text not null unique,
    public              boolean not null default false,
    file_size_limit     bigint,
    allowed_mime_types  text[],
    created_at          timestamptz not null default now()
);

create table if not exists storage.objects (
    id          uuid primary key default gen_random_uuid(),
    bucket_id   text not null references storage.buckets (id),
    name        text not null,
    owner       uuid,
    metadata    jsonb,
    created_at  timestamptz not null default now(),
    unique (bucket_id, name)
);

alter table storage.objects enable row level security;

grant usage on schema storage to anon, authenticated;
grant select on storage.buckets to anon, authenticated;
-- Như Supabase: cấp quyền bảng rồi để RLS quyết định.
grant all on storage.objects to anon, authenticated;
