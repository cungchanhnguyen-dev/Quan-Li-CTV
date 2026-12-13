-- =====================================================================
-- Studio - Migration 0005: quản lý xóa hẳn một cộng tác viên
-- Chạy sau 0004_ctv_details.sql.
--
-- Xóa tài khoản đăng nhập (auth.users) kéo theo hồ sơ, hồ sơ chi tiết, lời mời và thông báo của CTV đó
-- (các bảng này đều "on delete cascade"). App không có quyền xóa trực tiếp trong auth.users, nên việc xóa đi qua
-- hàm dưới đây: hàm tự kiểm tra người gọi là quản lý đang hoạt động và chỉ xóa được tài khoản vai trò CTV.
-- Ảnh giấy tờ trong bucket ctv-documents do app xóa qua Storage API trước khi gọi hàm này.
-- =====================================================================

create function public.delete_ctv(target uuid)
returns void
language plpgsql security definer set search_path = ''
as $$
begin
    if not public.is_manager() then
        raise exception 'Chỉ quản lý mới xóa được cộng tác viên.' using errcode = '42501';
    end if;
    -- Không xóa được tài khoản quản lý (kể cả chính mình) bằng hàm này: muốn xóa thì chuyển thành CTV trước.
    if not exists (select 1 from public.profiles where id = target and role = 'ctv') then
        raise exception 'Không tìm thấy cộng tác viên này.';
    end if;
    delete from auth.users where id = target;
end;
$$;

revoke all on function public.delete_ctv(uuid) from public, anon;
grant execute on function public.delete_ctv(uuid) to authenticated;
