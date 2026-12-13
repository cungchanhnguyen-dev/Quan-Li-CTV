-- =====================================================================
-- Studio - Migration 0008: email của CTV là thông tin liên hệ, tách khỏi tài khoản đăng nhập
-- Chạy sau 0007_remove_ctv_login.sql.
--
-- profiles.email vẫn là email đăng nhập (hoặc tên giữ chỗ "...@chua-co-email.invalid" khi CTV chưa có tài khoản).
-- profiles.contact_email là email liên hệ của CTV chưa có tài khoản đăng nhập: quản lý nhập trong "Sửa thông tin CTV"
-- mà không cần mật khẩu, và nó KHÔNG cho phép đăng nhập. CTV có tài khoản thì email liên hệ chính là email đăng nhập.
--
-- Hai hàm của 0006 / 0007 được định nghĩa lại để giữ đúng thông tin này:
--   remove_ctv_login: xóa tài khoản đăng nhập thì email cũ được giữ lại làm email liên hệ.
--   set_ctv_login:    khi CTV có email đăng nhập thật thì bỏ email liên hệ riêng (tránh hai email lệch nhau).
-- =====================================================================

alter table public.profiles add column contact_email text;

create or replace function public.remove_ctv_login(target uuid)
returns void
language plpgsql security definer set search_path = ''
as $$
declare
    placeholder text := 'da-xoa-tai-khoan-' || replace(target::text, '-', '') || '@chua-co-email.invalid';
begin
    if not public.is_manager() then
        raise exception 'Chỉ quản lý mới xóa được tài khoản đăng nhập của cộng tác viên.' using errcode = '42501';
    end if;
    if not exists (select 1 from public.profiles where id = target and role = 'ctv') then
        raise exception 'Không tìm thấy cộng tác viên này.';
    end if;

    update auth.users
       set email = placeholder,
           encrypted_password = extensions.crypt(gen_random_uuid()::text || gen_random_uuid()::text, extensions.gen_salt('bf'))
     where id = target;

    if to_regclass('auth.identities') is not null then
        execute 'update auth.identities set identity_data = identity_data || jsonb_build_object(''email'', $1) '
                'where user_id = $2 and provider = ''email''' using placeholder, target;
    end if;
    -- Thu hồi các phiên đang đăng nhập (token truy cập đã cấp còn hiệu lực tới khi hết hạn, mặc định tối đa 1 giờ).
    if to_regclass('auth.sessions') is not null then
        execute 'delete from auth.sessions where user_id::text = $1' using target::text;
    end if;
    if to_regclass('auth.refresh_tokens') is not null then
        execute 'delete from auth.refresh_tokens where user_id::text = $1' using target::text;
    end if;

    -- Email đăng nhập cũ ở lại làm email liên hệ của CTV.
    update public.profiles
       set contact_email = case when email like '%.invalid' then contact_email else email end,
           email = placeholder
     where id = target;
end;
$$;

create or replace function public.set_ctv_login(target uuid, new_email text, new_password text default null)
returns void
language plpgsql security definer set search_path = ''
as $$
declare
    clean_email text := lower(trim(coalesce(new_email, '')));
    set_password boolean := coalesce(new_password, '') <> '';
begin
    if not public.is_manager() then
        raise exception 'Chỉ quản lý mới đổi được thông tin đăng nhập của cộng tác viên.' using errcode = '42501';
    end if;
    if not exists (select 1 from public.profiles where id = target and role = 'ctv') then
        raise exception 'Không tìm thấy cộng tác viên này.';
    end if;
    if clean_email !~ '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$' then
        raise exception 'Email không hợp lệ.';
    end if;
    if set_password and length(new_password) < 6 then
        raise exception 'Mật khẩu cần ít nhất 6 ký tự.';
    end if;
    if exists (select 1 from auth.users where lower(email) = clean_email and id <> target) then
        raise exception 'Email này đã được dùng cho tài khoản khác.';
    end if;

    -- Mật khẩu lưu dạng bcrypt, cùng định dạng Supabase Auth dùng (pgcrypto nằm trong schema extensions).
    update auth.users
       set email = clean_email,
           email_confirmed_at = coalesce(email_confirmed_at, now()),
           encrypted_password = case when set_password
                                     then extensions.crypt(new_password, extensions.gen_salt('bf'))
                                     else encrypted_password end
     where id = target;

    -- Supabase Auth còn giữ email trong auth.identities (bản ghi của cách đăng nhập bằng email).
    if to_regclass('auth.identities') is not null then
        execute 'update auth.identities set identity_data = identity_data || jsonb_build_object(''email'', $1) '
                'where user_id = $2 and provider = ''email''' using clean_email, target;
    end if;

    update public.profiles set email = clean_email, contact_email = null where id = target;
end;
$$;
