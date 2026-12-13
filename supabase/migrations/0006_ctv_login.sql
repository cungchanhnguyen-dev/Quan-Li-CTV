-- =====================================================================
-- Studio - Migration 0006: quản lý đổi email đăng nhập / đặt mật khẩu tạm cho cộng tác viên
-- Chạy sau 0005_delete_ctv.sql.
--
-- Dùng khi CTV đổi email, quên mật khẩu, hoặc được nhập từ Excel mà chưa có email (tên đăng nhập giữ chỗ
-- "...@chua-co-email.invalid"). Email và mật khẩu nằm trong auth.users, app không sửa trực tiếp được, nên đi qua
-- hàm dưới đây. Hàm tự kiểm tra: người gọi là quản lý đang hoạt động, và tài khoản bị sửa có vai trò CTV
-- (không sửa được thông tin đăng nhập của quản lý khác).
--
-- Lưu ý bảo mật: quản lý đặt được mật khẩu của CTV tức là có thể đăng nhập thay CTV đó.
-- Chỉ cấp quyền quản lý cho người bạn tin tưởng.
-- =====================================================================

create function public.set_ctv_login(target uuid, new_email text, new_password text default null)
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

    update public.profiles set email = clean_email where id = target;
end;
$$;

revoke all on function public.set_ctv_login(uuid, text, text) from public, anon;
grant execute on function public.set_ctv_login(uuid, text, text) to authenticated;
