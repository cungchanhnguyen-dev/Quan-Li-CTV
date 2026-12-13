-- CHỈ DÙNG CHO BACKEND THỬ NGHIỆM CỤC BỘ. Bổ sung những thứ Supabase có sẵn mà migration 0006 cần:
-- cột auth.users.email_confirmed_at và hai hàm extensions.crypt / extensions.gen_salt của pgcrypto.
--
-- PostgreSQL nhúng ở đây không có pgcrypto, nên hai hàm dưới là BẢN THẾ ĐƠN GIẢN (SHA-256 có salt), chỉ để
-- luồng "quản lý đặt mật khẩu cho CTV" chạy được khi thử trên máy. Không dùng cho dữ liệu thật;
-- trên Supabase, extensions.crypt là bcrypt thật của pgcrypto.
alter table auth.users add column if not exists email_confirmed_at timestamptz default now();

create schema if not exists extensions;
grant usage on schema extensions to anon, authenticated, service_role;

create or replace function extensions.gen_salt(kind text)
returns text language sql volatile
as $$
    select '$local$' || md5(random()::text || clock_timestamp()::text);
$$;

-- Như crypt() thật: tham số thứ hai là salt, hoặc chính chuỗi băm đã lưu (phần đầu của nó là salt).
create or replace function extensions.crypt(password text, salt text)
returns text language sql immutable
as $$
    select '$local$' || split_part(salt, '$', 3) || '$'
           || encode(sha256(convert_to('$local$' || split_part(salt, '$', 3) || password, 'UTF8')), 'hex');
$$;
