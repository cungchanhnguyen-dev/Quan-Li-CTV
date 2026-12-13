-- =====================================================================
-- S Studio - Migration 0003: kho ảnh bìa giải đấu (Supabase Storage)
-- Chạy sau 0002_accounts.sql (Supabase SQL Editor hoặc `supabase db push`).
-- =====================================================================

-- Bucket CÔNG KHAI: ai có đường link ảnh đều xem được (app CTV tải ảnh không kèm đăng nhập).
-- Chỉ dùng cho ảnh bìa giải, không để tài liệu riêng tư vào đây.
-- App thu nhỏ ảnh và luôn tải lên dạng JPEG, nên giới hạn 2 MB và chỉ nhận image/jpeg.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('event-covers', 'event-covers', true, 2097152, array['image/jpeg'])
on conflict (id) do nothing;

-- Chỉ quản lý đang hoạt động được tải ảnh lên. Không có policy sửa/xóa: file đã tải lên không bị ghi đè;
-- ảnh không còn dùng thì quản trị viên dọn trong Supabase Dashboard (Storage).
create policy event_covers_manager_insert on storage.objects for insert to authenticated
    with check (bucket_id = 'event-covers' and (select public.is_manager()));
