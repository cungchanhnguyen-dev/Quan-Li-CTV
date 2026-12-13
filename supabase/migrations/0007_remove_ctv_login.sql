-- =====================================================================
-- Studio - Migration 0007: quản lý xóa tài khoản đăng nhập của cộng tác viên mà vẫn giữ thông tin CTV
-- Chạy sau 0006_ctv_login.sql.
--
-- "Xóa tài khoản" (Cài đặt -> Tài khoản và phân quyền) chỉ bỏ quyền đăng nhập: email đăng nhập đổi thành tên giữ chỗ
-- "...@chua-co-email.invalid" (giống CTV nhập từ Excel chưa có email), mật khẩu bị thay bằng chuỗi ngẫu nhiên không ai
-- biết, và các phiên đang đăng nhập bị thu hồi. Hồ sơ, hồ sơ chi tiết, ảnh giấy tờ và lời mời của CTV giữ nguyên.
-- Muốn cấp lại tài khoản: Quản lý CTV -> Sửa thông tin -> nhập email và mật khẩu tạm (hàm set_ctv_login).
-- Muốn xóa hẳn cả thông tin CTV: Quản lý CTV -> Xóa khỏi danh sách (hàm delete_ctv).
-- =====================================================================

create function public.remove_ctv_login(target uuid)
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

    update public.profiles set email = placeholder where id = target;
end;
$$;

revoke all on function public.remove_ctv_login(uuid) from public, anon;
grant execute on function public.remove_ctv_login(uuid) to authenticated;
