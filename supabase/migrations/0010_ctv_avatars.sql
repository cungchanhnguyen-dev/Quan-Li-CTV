-- =====================================================================
-- Studio - Migration 0010: kho ảnh đại diện của CTV (Supabase Storage)
-- Chạy sau 0009_invitation_emails.sql.
--
-- Quản lý chọn ảnh trong "Sửa thông tin CTV"; app cắt vuông, thu nhỏ, chuyển JPEG rồi tải lên đây và lưu
-- đường link vào profiles.avatar_url.
-- =====================================================================

-- Bucket CÔNG KHAI: ai có đường link ảnh đều xem được (danh sách CTV tải ảnh không kèm đăng nhập). Tên file là
-- một chuỗi ngẫu nhiên nên không đoán được. Không để giấy tờ hay tài liệu riêng tư vào đây.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('ctv-avatars', 'ctv-avatars', true, 1048576, array['image/jpeg'])
on conflict (id) do nothing;

-- Chỉ quản lý đang hoạt động được tải ảnh lên và xóa ảnh (app xóa ảnh cũ khi đổi / bỏ ảnh và khi xóa CTV).
-- Policy SELECT cần cho thao tác xóa qua API; xem ảnh bằng đường link công khai thì không cần policy.
create policy ctv_avatars_manager_select on storage.objects for select to authenticated
    using (bucket_id = 'ctv-avatars' and (select public.is_manager()));
create policy ctv_avatars_manager_insert on storage.objects for insert to authenticated
    with check (bucket_id = 'ctv-avatars' and (select public.is_manager()));
create policy ctv_avatars_manager_delete on storage.objects for delete to authenticated
    using (bucket_id = 'ctv-avatars' and (select public.is_manager()));
